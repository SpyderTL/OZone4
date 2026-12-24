using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

// Removes a bright green chroma background from a generated part image.
// Writes a transparent PNG cropped to the part, plus a dark preview PNG.
// Usage: ChromaKey.exe <in.jpg> <out.png> <preview.png>
static class ChromaKey
{
    static void Main(string[] args)
    {
        string inPath = args[0];
        string outPath = args[1];
        string prevPath = args[2];
        using (Bitmap src = new Bitmap(inPath))
        {
            int w = src.Width, h = src.Height;
            using (Bitmap dst = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            {
                int minX = w, minY = h, maxX = -1, maxY = -1;
                for (int y = 0; y < h; y++)
                {
                    for (int x = 0; x < w; x++)
                    {
                        Color c = src.GetPixel(x, y);
                        int r = c.R, g = c.G, b = c.B;
                        int other = Math.Max(r, b);
                        int dom = g - other;
                        // Soft key on how much green wins over red and blue.
                        float a;
                        if (dom <= 14) a = 1f;
                        else if (dom >= 52) a = 0f;
                        else a = 1f - (dom - 14) / 38f;
                        if (g < 70 || other > 150) a = 1f;
                        if (a < 0.06f) a = 0f;
                        // Despill: pull green down to the other channels.
                        if (dom > 0 && a < 1f)
                            g = other + (int)((g - other) * (1f - a) * 0.3f);
                        if (a > 0f)
                        {
                            if (x < minX) minX = x;
                            if (x > maxX) maxX = x;
                            if (y < minY) minY = y;
                            if (y > maxY) maxY = y;
                        }
                        dst.SetPixel(x, y, Color.FromArgb((int)(a * 255f), r, g, b));
                    }
                }
                if (maxX < 0) { Console.WriteLine("EMPTY"); return; }
                int pad = 2;
                minX = Math.Max(0, minX - pad); minY = Math.Max(0, minY - pad);
                maxX = Math.Min(w - 1, maxX + pad); maxY = Math.Min(h - 1, maxY + pad);
                Rectangle crop = new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1);
                using (Bitmap part = dst.Clone(crop, PixelFormat.Format32bppArgb))
                    part.Save(outPath, ImageFormat.Png);
                Console.WriteLine("CROP " + minX + " " + minY + " " + crop.Width + " " + crop.Height);

                // Preview: scaled part over dark gray, plus green check marks.
                int pw = 320;
                int ph = (int)(crop.Height * (float)pw / crop.Width);
                if (ph > 420) { ph = 420; pw = (int)(crop.Width * (float)ph / crop.Height); }
                using (Bitmap prev = new Bitmap(pw, ph, PixelFormat.Format32bppArgb))
                using (Graphics gr = Graphics.FromImage(prev))
                {
                    gr.Clear(Color.FromArgb(255, 40, 40, 50));
                    gr.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                    using (Bitmap part = dst.Clone(crop, PixelFormat.Format32bppArgb))
                    {
                        gr.DrawImage(part, new Rectangle(0, 0, pw, ph));
                    }
                    prev.Save(prevPath, ImageFormat.Png);
                }
            }
        }
    }
}
