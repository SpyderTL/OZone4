using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

// Draws a clear daytime sky horizon seen from high altitude and saves it as
// a JPEG backdrop. Deep blue sky at the top fades to pale haze at the
// horizon, with a thin layer of distant haze far below and a soft sun glow.
// Usage: SkyBackdropGenerator.exe <out.jpg> [width] [height]
static class SkyBackdropGenerator
{
    static void Main(string[] args)
    {
        string outPath = args[0];
        int w = args.Length > 1 ? int.Parse(args[1]) : 1392;
        int h = args.Length > 2 ? int.Parse(args[2]) : 752;
        float horizon = 0.64f; // horizon line as a fraction of the height
        Random rnd = new Random(7);

        // Pre-generate faint distant haze streaks just below the horizon.
        int streakCount = 40;
        float[] sx = new float[streakCount], sy = new float[streakCount];
        float[] sw = new float[streakCount], sh = new float[streakCount], sa = new float[streakCount];
        for (int i = 0; i < streakCount; i++)
        {
            sx[i] = (float)rnd.NextDouble() * w;
            sy[i] = horizon + 0.005f + (float)rnd.NextDouble() * 0.07f;
            sw[i] = 60f + (float)rnd.NextDouble() * 200f;
            sh[i] = 0.004f + (float)rnd.NextDouble() * 0.008f;
            sa[i] = 0.04f + (float)rnd.NextDouble() * 0.07f;
        }

        using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format24bppRgb))
        {
            for (int y = 0; y < h; y++)
            {
                float v = y / (float)h;
                for (int x = 0; x < w; x++)
                {
                    float u = x / (float)w;
                    // Sun direction: top right.
                    float sunDx = u - 0.86f, sunDy = v - (-0.04f);
                    float sunD = (float)Math.Sqrt(sunDx * sunDx * 1.6f + sunDy * sunDy);

                    float r, g, b;
                    if (v < horizon)
                    {
                        // Sky: deep blue at the top to pale blue at the horizon.
                        float t = v / horizon;
                        t = t * t * (3f - 2f * t);
                        r = Lerp(58f, 182f, t);
                        g = Lerp(118f, 212f, t);
                        b = Lerp(196f, 240f, t);
                        // Brighter toward the sun side.
                        float side = (float)Math.Max(0f, 1f - (float)Math.Abs(u - 0.86f) * 1.3f);
                        r += 26f * side * (1f - t * 0.5f);
                        g += 22f * side * (1f - t * 0.5f);
                        b += 14f * side * (1f - t * 0.5f);
                    }
                    else
                    {
                        // Distant haze layer far below the horizon.
                        float t = (v - horizon) / (1f - horizon);
                        r = Lerp(222f, 200f, t);
                        g = Lerp(233f, 214f, t);
                        b = Lerp(244f, 232f, t);
                    }

                    // Soft bright haze band along the horizon.
                    float band = (float)Math.Exp(-(float)Math.Pow((v - horizon) / 0.045f, 2f));
                    r += 26f * band;
                    g += 24f * band;
                    b += 18f * band;

                    // Soft sun glow.
                    float sun = (float)Math.Max(0f, 1f - sunD / 0.45f);
                    sun *= sun;
                    r += 60f * sun;
                    g += 56f * sun;
                    b += 42f * sun;

                    bmp.SetPixel(x, y, Color.FromArgb(Clamp(r), Clamp(g), Clamp(b)));
                }
            }
            // Faint distant cloud streaks just under the horizon.
            for (int i = 0; i < streakCount; i++)
            {
                int cx = (int)sx[i], cy = (int)(sy[i] * h);
                int rw = (int)(sw[i] * 0.5f), rh = Math.Max(2, (int)(sh[i] * h));
                for (int yy = -rh; yy <= rh; yy++)
                {
                    int py = cy + yy;
                    if (py < 0 || py >= h) continue;
                    float fy = 1f - (float)Math.Abs(yy) / (float)(rh + 0.01f);
                    for (int xx = -rw; xx <= rw; xx++)
                    {
                        int px = cx + xx;
                        if (px < 0 || px >= w) continue;
                        float fx = 1f - (float)Math.Abs(xx) / (float)(rw + 0.01f);
                        float a = sa[i] * fx * fx * fy;
                        if (a <= 0f) continue;
                        Color c = bmp.GetPixel(px, py);
                        int rr = (int)(c.R + (255 - c.R) * a);
                        int gg = (int)(c.G + (255 - c.G) * a);
                        int bb = (int)(c.B + (255 - c.B) * a);
                        bmp.SetPixel(px, py, Color.FromArgb(Clamp(rr), Clamp(gg), Clamp(bb)));
                    }
                }
            }
            bmp.Save(outPath, ImageFormat.Jpeg);
            Console.WriteLine("saved " + outPath + " " + w + "x" + h);
        }
    }

    static float Lerp(float a, float b, float t)
    {
        return a + (b - a) * t;
    }

    static int Clamp(float v)
    {
        int i = (int)(v + 0.5f);
        return i < 0 ? 0 : (i > 255 ? 255 : i);
    }
}
