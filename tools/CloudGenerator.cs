using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

// Generates random wispy daytime cloud images as PNG files with a
// transparent background. RGB holds white cloud color with soft grey
// mottled areas and the alpha channel holds the opacity, stored separately
// (straight alpha). Every cloud is wider than tall.
// Usage: CloudGenerator.exe <outDir> <count> <seed>
static class CloudGenerator
{
    static int Main(string[] args)
    {
        string outDir = args[0];
        int count = int.Parse(args[1]);
        int seed = int.Parse(args[2]);
        Directory.CreateDirectory(outDir);
        for (int i = 0; i < count; i++)
        {
            // First half: large cloud banks; second half: small puffs.
            bool large = i < count / 2;
            // Every cloud is wide: a long, low horizontal bank.
            int w = large ? 1000 : 560;
            int h = large ? 440 : 260;
            string path = Path.Combine(outDir, "cloud_r" + (i + 1).ToString("00") + ".png");
            MakeCloud(path, w, h, seed + i * 7919, large);
            Console.WriteLine(path);
        }
        return 0;
    }

    static void MakeCloud(string path, int w, int h, int seed, bool large)
    {
        Random rnd = new Random(seed);
        int puffCount = large ? 26 : 12;
        float[] px = new float[puffCount];
        float[] py = new float[puffCount];
        float[] prx = new float[puffCount];
        float[] pry = new float[puffCount];
        float[] pang = new float[puffCount];
        // Wide cloud bank: puffs spread along a long, low horizontal band.
        float baseY = h * 0.80f;
        for (int i = 0; i < puffCount; i++)
        {
            float rx = (float)(rnd.NextDouble() * 2.0 - 1.0);
            float top = 1f - Math.Abs(rx);
            px[i] = w * 0.5f + rx * w * 0.34f;
            py[i] = baseY - h * (0.05f + top * (0.10f + 0.20f * (float)rnd.NextDouble()) + 0.06f * (float)rnd.NextDouble());
            float r = h * (large ? 0.20f : 0.22f) * (0.70f + 0.60f * (float)rnd.NextDouble()) * (0.75f + 0.45f * top);
            // Long stretched puffs give a wind-swept, wide shape.
            float stretch = 1.2f + (float)rnd.NextDouble() * 1.2f;
            prx[i] = r * stretch;
            pry[i] = r / (float)Math.Sqrt(stretch);
            pang[i] = ((float)rnd.NextDouble() - 0.5f) * 0.3f;
        }
        float brx = w * 0.30f;
        float bry = h * 0.24f;
        float bcx = w * 0.5f, bcy = baseY - h * 0.09f;

        using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        {
            int n = w * h;
            float[] field = new float[n];   // smooth puff height field for shading
            float[] density = new float[n]; // eroded cloud density
            float[] alpha = new float[n];
            float[] mottle = new float[n];

            // Pass 1: cloud shape, wispy alpha and surface detail.
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    float f = 0f;
                    for (int i = 0; i < puffCount; i++)
                    {
                        float dx = x - px[i], dy = y - py[i];
                        if (pang[i] != 0f)
                        {
                            float ca = (float)Math.Cos(pang[i]), sa = (float)Math.Sin(pang[i]);
                            float tx = dx * ca + dy * sa;
                            float ty = -dx * sa + dy * ca;
                            dx = tx; dy = ty;
                        }
                        float q = dx * dx / (prx[i] * prx[i]) + dy * dy / (pry[i] * pry[i]);
                        if (q < 4.5f) f += (float)Math.Exp(-1.6f * q);
                    }
                    float bdx = x - bcx, bdy = y - bcy;
                    float bq = bdx * bdx / (brx * brx) + bdy * bdy / (bry * bry);
                    if (bq < 4.5f) f += 0.85f * (float)Math.Exp(-1.5f * bq);

                    // Gently flatten the cloud base.
                    float baseCut = (baseY + h * 0.07f - y) / (h * 0.12f);
                    baseCut = Clamp(baseCut, 0f, 1f);
                    f *= baseCut * baseCut * (3f - 2f * baseCut);

                    // Warped fractal noise tears the cloud into wisps.
                    float sx = x / (float)w, sy = y / (float)h;
                    float warpX = (Fbm(sx * 5f + 11.3f, sy * 5f + 3.1f, seed + 21, 4) - 0.5f) * 0.12f;
                    float warpY = (Fbm(sx * 5f + 7.7f, sy * 5f + 19.2f, seed + 22, 4) - 0.5f) * 0.12f;
                    float n1 = Fbm((sx + warpX) * 4.5f, (sy + warpY) * 4.5f, seed + 1, 5);
                    float n2 = Fbm((sx + warpX * 2.0f) * 11f, (sy + warpY * 2.0f) * 11f, seed + 2, 4);
                    float n3 = Fbm(sx * 26f, sy * 26f, seed + 3, 4);
                    float n4 = Fbm(sx * 64f, sy * 64f, seed + 4, 3);
                    // Ridged noise makes thin strands and feathery tails.
                    float ridge = 1f - Math.Abs(2f * n2 - 1f);
                    float ridge2 = 1f - Math.Abs(2f * n4 - 1f);

                    // Noise eats deep into the puff field; thin parts fray out.
                    float erosion = 0.95f * (n1 - 0.5f) + 0.75f * (n2 - 0.5f) + 0.45f * (n3 - 0.5f);
                    float d = f * 0.82f + erosion - 0.26f;
                    int idx = y * w + x;
                    field[idx] = f;
                    density[idx] = d;
                    float a = Clamp(d / 0.40f, 0f, 1f);
                    if (a > 0f)
                    {
                        // Strands: fluffy core, stringy edges.
                        float core = Clamp(f * 0.85f, 0f, 1f);
                        float strands = 0.45f + 0.55f * ridge * (0.65f + 0.35f * ridge2);
                        a *= core * 0.38f + strands * 0.62f + (strands - 0.5f) * (1f - core) * 0.6f;
                        // Denser cloud body: less see-through.
                        a = Clamp(a * 1.5f, 0f, 1f);
                        // Fade to zero near the canvas border so no image edge shows.
                        float ex = Math.Min(x, w - 1 - x) / (w * 0.10f);
                        float ey = Math.Min(y, h - 1 - y) / (h * 0.10f);
                        float border = Clamp(Math.Min(ex, ey), 0f, 1f);
                        a *= border * border * (3f - 2f * border);
                        alpha[idx] = Clamp(a, 0f, 1f);
                    }
                    mottle[idx] = 0.20f * (n2 - 0.5f) + 0.12f * (n3 - 0.5f);
                }
            }

            // Pass 2: write pure white color with the alpha channel carrying
            // all of the shape. There is no shadow color.
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    float a = alpha[y * w + x];
                    if (a <= 0f)
                    {
                        bmp.SetPixel(x, y, Color.FromArgb(0, 0, 0, 0));
                        continue;
                    }
                    // Grey areas: soft cloudy mottling and a slightly deeper grey
                    // in the thick body. No flat shadow under the cloud.
                    int idx = y * w + x;
                    float thick = Clamp(density[idx] * 1.5f, 0f, 1f);
                    float l = Clamp(0.76f + 1.9f * mottle[idx] + 0.16f * (0.5f - thick), 0f, 1f);
                    float t = Clamp((l - 0.28f) / 0.56f, 0f, 1f);
                    t = t * t * (3f - 2f * t);
                    int r = (int)(204 + (255 - 204) * t);
                    int g = (int)(210 + (255 - 210) * t);
                    int b = (int)(220 + (255 - 220) * t);
                    int ia = (int)(a * 255f);
                    bmp.SetPixel(x, y, Color.FromArgb(ia, r, g, b));
                }
            }

            // Soften the edge by one small blur pass.
            Blur(bmp, w, h);
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static void Blur(Bitmap bmp, int w, int h)
    {
        int n = w * h;
        byte[] r0 = new byte[n], g0 = new byte[n], b0 = new byte[n], a0 = new byte[n];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                Color c = bmp.GetPixel(x, y);
                r0[y * w + x] = c.R; g0[y * w + x] = c.G; b0[y * w + x] = c.B; a0[y * w + x] = c.A;
            }
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int sa = 0, cnt = 0, sr = 0, sg = 0, sb = 0;
                for (int dy = -1; dy <= 1; dy++)
                {
                    int yy = y + dy;
                    if (yy < 0 || yy >= h) continue;
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        int xx = x + dx;
                        if (xx < 0 || xx >= w) continue;
                        int idx = yy * w + xx;
                        sa += a0[idx];
                        if (a0[idx] > 0)
                        {
                            sr += r0[idx]; sg += g0[idx]; sb += b0[idx];
                            cnt++;
                        }
                    }
                }
                if (sa == 0) { bmp.SetPixel(x, y, Color.FromArgb(0, 0, 0, 0)); continue; }
                if (cnt == 0) cnt = 1;
                bmp.SetPixel(x, y, Color.FromArgb(sa / 9, sr / cnt, sg / cnt, sb / cnt));
            }
    }

    static float Clamp(float v, float lo, float hi)
    {
        return v < lo ? lo : (v > hi ? hi : v);
    }

    static float Hash(int x, int y, int seed)
    {
        unchecked
        {
            uint h = (uint)(x * 374761393) + (uint)(y * 668265263) + (uint)(seed * 1274126177);
            h = (h ^ (h >> 13)) * 1274126177u;
            h ^= h >> 16;
            return (h & 0xFFFFFFu) / 16777215f;
        }
    }

    static float Noise(float x, float y, int seed)
    {
        int xi = (int)(float)Math.Floor(x);
        int yi = (int)(float)Math.Floor(y);
        float fx = x - xi, fy = y - yi;
        float u = fx * fx * (3f - 2f * fx);
        float v = fy * fy * (3f - 2f * fy);
        float a = Hash(xi, yi, seed);
        float b = Hash(xi + 1, yi, seed);
        float c = Hash(xi, yi + 1, seed);
        float d = Hash(xi + 1, yi + 1, seed);
        float top = a + (b - a) * u;
        float bot = c + (d - c) * u;
        return top + (bot - top) * v;
    }

    static float Fbm(float x, float y, int seed, int octaves)
    {
        float sum = 0f, amp = 0.5f, norm = 0f, f = 1f;
        for (int i = 0; i < octaves; i++)
        {
            sum += amp * Noise(x * f, y * f, seed + i * 131);
            norm += amp;
            f *= 2.03f;
            amp *= 0.5f;
        }
        return sum / norm;
    }
}
