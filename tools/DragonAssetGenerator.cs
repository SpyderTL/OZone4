using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

// Generates the procedural dragon close-up frames used by DragonVisualization.
// Compile on Windows with the .NET Framework csc.exe and System.Drawing.dll.
static class DragonAssetGenerator
{
    const int W = 1280;
    const int H = 720;

    const float EyeX = 642f;
    const float EyeY = 342f;
    const float EyeAngle = -0.105f;
    const float EyeHalfWidth = 252f;
    const float UpperOpen = 118f;
    const float LowerOpen = 84f;
    const float IrisRadius = 138f;
    const float EyeSphereRadius = 315f;
    const int FrameCount = 8;
    // Cropped eye area used by the layered DragonVisualization2 assets.
    const int CropX = 300;
    const int CropY = 120;
    const int CropW = 680;
    const int CropH = 420;

    static void Main(string[] args)
    {
        string outDir = args.Length > 0 ? args[0] : ".";
        Directory.CreateDirectory(outDir);

        float[] height = new float[W * H];
        float[] rock = new float[W * H];
        float[] randBuf = new float[W * H];
        byte[] skin = new byte[W * H * 3];

        float ca = (float)Math.Cos(EyeAngle);
        float sa = (float)Math.Sin(EyeAngle);

        Console.WriteLine("building scale height field...");
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;

                // Smaller, finer scales near the eye; larger plates on brow and cheek.
                float r = (float)Math.Sqrt((lx / 1.12f) * (lx / 1.12f) + (ly / 0.86f) * (ly / 0.86f));
                float dense = Smooth(500f, 130f, r);
                float scaleSize = Lerp(61f, 27f, dense);
                // brow and nose bridge have larger scales
                float browMask = Gauss(lx, ly + 190f, 300f, 78f);
                float bridgeMask = Gauss(lx - 330f, ly - 20f, 190f, 150f);
                scaleSize += 16f * browMask + 10f * bridgeMask;

                float warpX = 18f * Fbm(x * 0.0065f, y * 0.0065f, 11) + 6f * Fbm(x * 0.022f, y * 0.022f, 12);
                float warpY = 16f * Fbm(x * 0.0065f + 13.7f, y * 0.0065f + 7.1f, 13) + 5f * Fbm(x * 0.022f + 3f, y * 0.022f + 9f, 14);

                float gx = (x + warpX) / scaleSize;
                float gy = (y + warpY) / (scaleSize * 1.12f);

                Voronoi v = FindVoronoi(gx, gy, 17);
                float edge = Clamp((v.f2 - v.f1) / 0.58f, 0f, 1f);
                float dome = Smooth(0.015f, 0.78f, edge);
                float plate = Smooth(0f, 0.25f, edge);
                float cellHeight = 0.62f * dome + 0.38f * plate;
                float cellVar = Hash(v.cx, v.cy, 23);
                cellHeight *= 0.80f + 0.25f * cellVar;

                // Directional shingle tilt inside each scale.
                float toward = Clamp((v.dx * -0.35f + v.dy * -0.55f), -1f, 1f);
                cellHeight += 0.10f * toward * dome;

                float micro = 0.055f * Fbm(x * 0.115f, y * 0.115f, 33) + 0.025f * ValueNoise(x * 0.31f, y * 0.31f, 44);

                // Eyelid skin has smaller, softer scales than the surrounding face.
                float lidMask = Gauss(lx, ly - 6f, 235f, 86f);
                cellHeight *= 1f - 0.60f * lidMask;

                float h = cellHeight + micro;

                // Large head forms.
                float brow = Gauss(lx, ly + 182f, 310f, 82f);
                float browLower = Gauss(lx + 40f, ly + 112f, 250f, 45f);
                float bridge = Gauss(lx - 345f, ly - 15f, 210f, 175f);
                float cheek = Gauss(lx + 190f, ly - 230f, 280f, 130f);
                float snout = Gauss(lx - 430f, ly - 145f, 230f, 160f);
                h += 0.85f * brow + 0.28f * browLower + 0.55f * bridge + 0.42f * cheek + 0.38f * snout;

                // Eye socket depression and closed eyelid bulge.
                float socket = Gauss(lx, ly - 8f, 285f, 155f);
                h -= 0.32f * socket;

                float u = lx / EyeHalfWidth;
                float q = Math.Abs(u) < 1f ? (float)Math.Pow(1f - u * u, 0.72f) : 0f;
                float seam = 9f * q + 1.5f * (float)Math.Sin(lx * 0.045f) * q;
                float lidBulge = lidMask;
                h += 0.50f * lidBulge;

                // Crease of the closed eyelid seam.
                if (Math.Abs(u) < 1f && q > 0.001f)
                {
                    float d = ly - seam;
                    h -= 0.85f * (float)Math.Exp(-(d * d) / 28f) * Smooth(0f, 0.12f, q) * (0.45f + 0.55f * lidMask);
                }

                // Wrinkles and folds radiating around the eye.
                float angle = (float)Math.Atan2(ly, lx);
                float ringR = (float)Math.Sqrt(lx * lx + ly * ly);
                float foldMask = Smooth(250f, 290f, ringR) * (1f - Smooth(430f, 560f, ringR));
                h += 0.030f * foldMask * (float)Math.Sin(angle * 12f + 2f * Fbm(x * 0.018f, y * 0.018f, 55));

                int i = y * W + x;
                height[i] = h;
                rock[i] = edge;
                randBuf[i] = cellVar;
            }
        }

        Console.WriteLine("shading skin...");
        Vector3 light = Normalize(new Vector3(-0.43f, -0.64f, 0.63f));
        Vector3 light2 = Normalize(new Vector3(0.62f, 0.20f, 0.42f));
        Vector3 half = Normalize(new Vector3(light.X, light.Y, light.Z + 1f));
        float bump = 30f;

        for (int y = 0; y < H; y++)
        {
            int ym = Math.Max(0, y - 1);
            int yp = Math.Min(H - 1, y + 1);
            for (int x = 0; x < W; x++)
            {
                int xm = Math.Max(0, x - 1);
                int xp = Math.Min(W - 1, x + 1);
                int i = y * W + x;

                float dhdx = (height[y * W + xp] - height[y * W + xm]) * 0.5f;
                float dhdy = (height[yp * W + x] - height[ym * W + x]) * 0.5f;
                Vector3 n = Normalize(new Vector3(-dhdx * bump, -dhdy * bump, 1f));

                float ndl = Math.Max(0f, n.X * light.X + n.Y * light.Y + n.Z * light.Z);
                float ndh = Math.Max(0f, n.X * half.X + n.Y * half.Y + n.Z * half.Z);
                float ndl2 = Math.Max(0f, n.X * light2.X + n.Y * light2.Y + n.Z * light2.Z);

                float edge = rock[i];
                float cellVar = randBuf[i];
                float mott = Fbm(x * 0.011f, y * 0.011f, 71);
                float mott2 = Fbm(x * 0.035f + 5f, y * 0.035f + 2f, 72);
                float fine = Fbm(x * 0.19f, y * 0.19f, 73);

                // Dark emerald / charcoal scale albedo with per-scale variation.
                float ar = Lerp(18f, 49f, cellVar) + 11f * mott + 8f * mott2;
                float ag = Lerp(32f, 78f, cellVar) + 16f * mott + 10f * mott2;
                float ab = Lerp(27f, 53f, cellVar) + 8f * mott + 4f * mott2;

                // Slight warm/gold and teal shifts on some scales.
                float hueShift = Fbm(x * 0.006f + 21f, y * 0.006f + 4f, 74);
                ar += 24f * Math.Max(0f, hueShift - 0.58f);
                ag += 6f * Math.Max(0f, 0.45f - hueShift) * 4f;
                ab += 18f * Math.Max(0f, 0.45f - hueShift);

                // Dark crevices, raised scale tops, pale overlapping edge rims.
                float groove = Smooth(0.0f, 0.34f, edge);
                float ao = 0.22f + 0.78f * groove;
                float rim = (float)Math.Exp(-((edge - 0.105f) * (edge - 0.105f)) / 0.0035f);
                ar += 15f * rim;
                ag += 21f * rim;
                ab += 11f * rim;

                // Micro texture and pores.
                ar *= 0.86f + 0.26f * fine;
                ag *= 0.86f + 0.26f * fine;
                ab *= 0.88f + 0.22f * fine;

                // Darken the eye socket a little.
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;
                float socketDark = Gauss(lx, ly - 8f, 300f, 165f);
                float localAO = ao * (1f - 0.30f * socketDark);

                // Dim key light + strong wet specular.
                float diffuse = 0.06f + 0.92f * ndl * localAO;
                float spec = (float)(Math.Pow(ndh, 38f) * 0.62f + Math.Pow(ndh, 170f) * 0.95f);
                float wetMask = 0.42f + 0.58f * Smooth(0.05f, 0.66f, edge);
                spec *= wetMask * localAO;
                float fres = (float)Math.Pow(1f - n.Z, 3f);
                float rimLight = fres * (0.35f + 0.65f * ndl2) * 0.55f;

                // Extra damp sparkle in crevice edges.
                float sparkleNoise = ValueNoise(x * 0.43f, y * 0.43f, 91);
                float sparkle = (float)(Smooth(0.86f, 0.97f, sparkleNoise) * Math.Pow(ndh, 28f) * 0.8f);

                float r = ar * diffuse + spec * 182f + sparkle * 120f + rimLight * 0f + fres * ndl2 * 34f;
                float g = ag * diffuse + spec * 235f + sparkle * 160f + fres * ndl2 * 62f;
                float b = ab * diffuse + spec * 218f + sparkle * 150f + fres * ndl2 * 52f;

                // Vignette and slight depth fade at the edges.
                float vx = (x - W * 0.5f) / (W * 0.62f);
                float vy = (y - H * 0.5f) / (H * 0.68f);
                float vig = 1f - 0.58f * (float)Math.Pow(Clamp((float)Math.Sqrt(vx * vx + vy * vy), 0f, 1f), 1.7f);

                // Subtle grain.
                float grain = (Hash(x, y, 97) - 0.5f) * 4.5f;

                r = r * vig + grain;
                g = g * vig + grain;
                b = b * vig + grain;

                int p = i * 3;
                skin[p] = ToByte(r);
                skin[p + 1] = ToByte(g);
                skin[p + 2] = ToByte(b);
            }
        }

        // Closed eyelid seam darkening and a soft highlight on the upper lid.
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;
                float u = lx / EyeHalfWidth;
                if (Math.Abs(u) >= 1f)
                    continue;
                float q = (float)Math.Pow(1f - u * u, 0.72f);
                if (q <= 0.001f)
                    continue;
                float seam = 9f * q + 1.5f * (float)Math.Sin(lx * 0.045f) * q;
                float d = ly - seam;
                float dark = (float)Math.Exp(-(d * d) / 30f) * Smooth(0f, 0.10f, q);
                float shadow = (float)Math.Exp(-((d - 8f) * (d - 8f)) / 80f) * q;
                float lidHi = (float)Math.Exp(-((ly - seam + 22f) * (ly - seam + 22f)) / 380f) * q;
                int p = (y * W + x) * 3;
                float r = skin[p] * (1f - 0.93f * dark) * (1f - 0.35f * shadow) + 18f * lidHi;
                float g = skin[p + 1] * (1f - 0.93f * dark) * (1f - 0.35f * shadow) + 25f * lidHi;
                float b = skin[p + 2] * (1f - 0.93f * dark) * (1f - 0.35f * shadow) + 20f * lidHi;
                skin[p] = ToByte(r);
                skin[p + 1] = ToByte(g);
                skin[p + 2] = ToByte(b);
            }
        }

        Console.WriteLine("writing layered dragon assets...");
        SaveJpeg(skin, Path.Combine(outDir, "dragon_head.jpg"), 94L);
        byte[] eyeLayer = new byte[CropW * CropH * 4];
        RenderEyeLayer(eyeLayer, ca, sa);
        SavePngRgba(eyeLayer, CropW, CropH, Path.Combine(outDir, "dragon_eye.png"));
        for (int f = 0; f < FrameCount; f++)
        {
            float openness = f / (float)(FrameCount - 1);
            byte[] lidLayer = new byte[CropW * CropH * 4];
            RenderLidLayer(lidLayer, openness, skin, ca, sa);
            SavePngRgba(lidLayer, CropW, CropH, Path.Combine(outDir, "dragon_lid_" + f + ".png"));
            Console.WriteLine("wrote dragon_lid_" + f + ".png");
        }

        for (int f = 0; f < FrameCount; f++)
        {
            float openness = f / (float)(FrameCount - 1);
            byte[] frame = new byte[skin.Length];
            Buffer.BlockCopy(skin, 0, frame, 0, skin.Length);
            if (f > 0)
                RenderEye(frame, openness, ca, sa);

            string path = Path.Combine(outDir, "dragon_" + f + ".jpg");
            SaveJpeg(frame, path, 94L);
            Console.WriteLine("wrote " + path);
        }
    }

    static void RenderEye(byte[] frame, float o, float ca, float sa)
    {
        Vector3 light = Normalize(new Vector3(-0.43f, -0.64f, 0.63f));
        Vector3 half = Normalize(new Vector3(light.X, light.Y, light.Z + 1f));

        int x0 = (int)Math.Floor(EyeX - EyeHalfWidth - 50f);
        int x1 = (int)Math.Ceiling(EyeX + EyeHalfWidth + 50f);
        int y0 = (int)Math.Floor(EyeY - 250f);
        int y1 = (int)Math.Ceiling(EyeY + 250f);
        x0 = Math.Max(0, x0); x1 = Math.Min(W - 1, x1);
        y0 = Math.Max(0, y0); y1 = Math.Min(H - 1, y1);

        for (int y = y0; y <= y1; y++)
        {
            for (int x = x0; x <= x1; x++)
            {
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;
                float u = lx / EyeHalfWidth;
                if (Math.Abs(u) >= 1.08f)
                    continue;

                float q = 1f - u * u;
                if (q <= 0f)
                    q = 0f;
                else
                    q = (float)Math.Pow(q, 0.72f);
                float seam = 9f * q + 1.5f * (float)Math.Sin(lx * 0.045f) * q;
                float upper = Lerp(seam, -UpperOpen * q, o);
                float lower = Lerp(seam, LowerOpen * q, o);

                if (Math.Abs(u) < 1f)
                {
                    float s = Math.Min(ly - upper, lower - ly);
                    if (s < -0.5f && s > -22f)
                    {
                        // Soft eyelid crease on the skin around the opening.
                        float a = (float)Math.Exp(s / 3.2f) * 0.72f;
                        int p = (y * W + x) * 3;
                        frame[p] = (byte)(frame[p] * (1f - a) + 5f * a);
                        frame[p + 1] = (byte)(frame[p + 1] * (1f - a) + 7f * a);
                        frame[p + 2] = (byte)(frame[p + 2] * (1f - a) + 6f * a);
                    }
                }

                // 2x2 supersampling of the eyelid edge.
                float er = 0f, eg = 0f, eb = 0f;
                float cover = 0f;
                for (int sy = 0; sy < 2; sy++)
                {
                    for (int sx = 0; sx < 2; sx++)
                    {
                        float ssx = x + (sx == 0 ? 0.25f : 0.75f) - EyeX;
                        float ssy = y + (sy == 0 ? 0.25f : 0.75f) - EyeY;
                        float slx = ssx * ca + ssy * sa;
                        float sly = -ssx * sa + ssy * ca;
                        float su = slx / EyeHalfWidth;
                        if (Math.Abs(su) >= 1f)
                            continue;
                        float sq = 1f - su * su;
                        if (sq <= 0f)
                            continue;
                        sq = (float)Math.Pow(sq, 0.72f);
                        float sseam = 9f * sq + 1.5f * (float)Math.Sin(slx * 0.045f) * sq;
                        float supper = Lerp(sseam, -UpperOpen * sq, o);
                        float slower = Lerp(sseam, LowerOpen * sq, o);
                        if (sly <= supper || sly >= slower)
                            continue;

                        float r, g, b;
                        EyeColor(slx, sly, su, supper, slower, light, half, out r, out g, out b);
                        er += r; eg += g; eb += b;
                        cover += 1f;
                    }
                }
                if (cover > 0f)
                {
                    cover *= 0.25f;
                    er *= 0.25f; eg *= 0.25f; eb *= 0.25f;
                    int p = (y * W + x) * 3;
                    frame[p] = ToByte(frame[p] * (1f - cover) + er);
                    frame[p + 1] = ToByte(frame[p + 1] * (1f - cover) + eg);
                    frame[p + 2] = ToByte(frame[p + 2] * (1f - cover) + eb);
                }
            }
        }
    }

    static void RenderEyeLayer(byte[] rgba, float ca, float sa)
    {
        Vector3 light = Normalize(new Vector3(-0.43f, -0.64f, 0.63f));
        Vector3 half = Normalize(new Vector3(light.X, light.Y, light.Z + 1f));
        float o = 1f;

        for (int iy = 0; iy < CropH; iy++)
        {
            int y = CropY + iy;
            for (int ix = 0; ix < CropW; ix++)
            {
                int x = CropX + ix;
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;

                // Draw a margin around the full opening so the eye can move under the lids.
                if (Math.Abs(lx) > EyeHalfWidth + 40f || ly < -UpperOpen - 40f || ly > LowerOpen + 40f)
                    continue;

                float u = lx / EyeHalfWidth;
                float q = Math.Abs(u) < 1f ? (float)Math.Pow(1f - u * u, 0.72f) : 0f;
                float seam = 9f * q + 1.5f * (float)Math.Sin(lx * 0.045f) * q;
                float upper = Lerp(seam, -UpperOpen * q, o);
                float lower = Lerp(seam, LowerOpen * q, o);

                float r, g, b;
                EyeColor(lx, ly, u, upper, lower, light, half, out r, out g, out b);

                int p = (iy * CropW + ix) * 4;
                rgba[p] = ToByte(r);
                rgba[p + 1] = ToByte(g);
                rgba[p + 2] = ToByte(b);
                rgba[p + 3] = 255;
            }
        }
    }

    static void RenderLidLayer(byte[] rgba, float o, byte[] skin, float ca, float sa)
    {
        for (int iy = 0; iy < CropH; iy++)
        {
            int y = CropY + iy;
            for (int ix = 0; ix < CropW; ix++)
            {
                int x = CropX + ix;
                float dx = x - EyeX;
                float dy = y - EyeY;
                float lx = dx * ca + dy * sa;
                float ly = -dx * sa + dy * ca;
                float u = lx / EyeHalfWidth;
                float q = Math.Abs(u) < 1f ? (float)Math.Pow(1f - u * u, 0.72f) : 0f;
                float seam = 9f * q + 1.5f * (float)Math.Sin(lx * 0.045f) * q;
                float upper = Lerp(seam, -UpperOpen * q, o);
                float lower = Lerp(seam, LowerOpen * q, o);

                // Count subsamples inside the opening; the rest is opaque eyelid skin.
                int inside = 0;
                for (int sy = 0; sy < 2; sy++)
                {
                    for (int sx = 0; sx < 2; sx++)
                    {
                        float ssx = x + (sx == 0 ? 0.25f : 0.75f) - EyeX;
                        float ssy = y + (sy == 0 ? 0.25f : 0.75f) - EyeY;
                        float slx = ssx * ca + ssy * sa;
                        float sly = -ssx * sa + ssy * ca;
                        float su = slx / EyeHalfWidth;
                        if (Math.Abs(su) >= 1f)
                            continue;
                        float sq = 1f - su * su;
                        if (sq <= 0f)
                            continue;
                        sq = (float)Math.Pow(sq, 0.72f);
                        float sseam = 9f * sq + 1.5f * (float)Math.Sin(slx * 0.045f) * sq;
                        float supper = Lerp(sseam, -UpperOpen * sq, o);
                        float slower = Lerp(sseam, LowerOpen * sq, o);
                        if (sly > supper && sly < slower)
                            inside++;
                    }
                }

                int sp = (y * W + x) * 3;
                float r = skin[sp];
                float g = skin[sp + 1];
                float b = skin[sp + 2];

                // Match the soft eyelid crease made by RenderEye.
                if (o > 0f && Math.Abs(u) < 1f)
                {
                    float s = Math.Min(ly - upper, lower - ly);
                    if (s < -0.5f && s > -22f)
                    {
                        float a = (float)Math.Exp(s / 3.2f) * 0.72f;
                        r = r * (1f - a) + 5f * a;
                        g = g * (1f - a) + 7f * a;
                        b = b * (1f - a) + 6f * a;
                    }
                }

                int p = (iy * CropW + ix) * 4;
                rgba[p] = ToByte(r);
                rgba[p + 1] = ToByte(g);
                rgba[p + 2] = ToByte(b);
                rgba[p + 3] = (byte)Math.Round((4 - inside) * 63.75f);
            }
        }
    }

    static void EyeColor(float lx, float ly, float u, float upper, float lower,
        Vector3 light, Vector3 half, out float r, out float g, out float b)
    {
        float ix = lx;
        float iy = ly - 2f;
        float ir = (float)Math.Sqrt(ix * ix + iy * iy);
        float theta = (float)Math.Atan2(iy, ix);
        float fx = (float)Math.Cos(theta);
        float fy = (float)Math.Sin(theta);

        if (ir < IrisRadius)
        {
            float rn = ir / IrisRadius;

            // Golden-yellow fibrous iris.
            float fiber1 = ValueNoise(fx * (8f + rn * 3f) + 41.1f, fy * (8f + rn * 3f) + 17.7f, 201);
            float fiber2 = ValueNoise(fx * (24f + rn * 5f) + 31f, fy * (24f + rn * 5f) + 27f, 202);
            float fiber3 = ValueNoise(fx * 58f + 50f, fy * 58f + 50f, 203);
            float fiber = 0.42f * fiber1 + 0.34f * fiber2 + 0.24f * fiber3;

            r = Lerp(242f, 158f, rn);
            g = Lerp(198f, 112f, rn);
            b = Lerp(62f, 20f, rn);
            float fmix = 0.52f + 0.86f * fiber;
            r *= fmix;
            g *= fmix * 0.93f;
            b *= fmix * 0.66f;

            // Bright collarette ring around the pupil.
            float ring = (float)Math.Exp(-((rn - 0.36f) * (rn - 0.36f)) / 0.0075f);
            r += 78f * ring;
            g += 62f * ring;
            b += 20f * ring;

            // Dark iris crypts and speckles.
            float crypt = Smooth(0.60f, 0.80f,
                ValueNoise(fx * 17f + rn * 3f + 70f, fy * 17f + rn * 3f + 90f, 204));
            float cMask = Smooth(0.30f, 0.42f, rn) * (1f - Smooth(0.78f, 0.90f, rn));
            float cAmt = 1f - 0.30f * crypt * cMask;
            r *= cAmt; g *= cAmt; b *= cAmt;

            // Dark limbal ring at the iris edge.
            float limb = Smooth(0.84f, 1.0f, rn);
            r = Lerp(r, 18f, limb * 0.94f);
            g = Lerp(g, 14f, limb * 0.94f);
            b = Lerp(b, 7f, limb * 0.94f);

            // Vertical slit pupil, pointed at top and bottom.
            float pv = iy / (IrisRadius * 0.84f);
            float shape = Math.Abs(pv) < 1f ? (float)Math.Pow(1f - pv * pv, 0.62f) : 0f;
            float halfW = 14.5f * shape;
            float pupil = 1f - Smooth(halfW - 2.2f, halfW + 1.6f, Math.Abs(ix));
            r = Lerp(r, 2f, pupil);
            g = Lerp(g, 2f, pupil);
            b = Lerp(b, 3f, pupil);

            // Subtle amber glow right at the pupil edge.
            float pupilGlow = (float)Math.Exp(-((Math.Abs(ix) - halfW - 4f) * (Math.Abs(ix) - halfW - 4f)) / 30f)
                * Smooth(0.08f, 0.28f, rn) * (1f - pupil);
            r += 20f * pupilGlow;
            g += 14f * pupilGlow;
        }
        else
        {
            // Dark, slightly veined sclera.
            float vn = Fbm(lx * 0.035f + 20f, ly * 0.035f + 10f, 211);
            float vein = (float)Math.Pow(Math.Abs(Fbm(lx * 0.018f + 3f, ly * 0.05f + 7f, 212) - 0.5f) * 2f, 6f);
            r = 13f + 5f * vn + 20f * vein;
            g = 19f + 8f * vn + 7f * vein;
            b = 13f + 4f * vn + 5f * vein;
        }

        // Eyelid shadows falling on the eyeball.
        float dU = ly - upper;
        float dL = lower - ly;
        float upperShadow = 0.30f + 0.70f * Smooth(0f, 26f, dU);
        float lowerShadow = 0.62f + 0.38f * Smooth(0f, 18f, dL);
        float sideFade = 0.55f + 0.45f * Smooth(0.02f, 0.22f, 1f - Math.Abs(u));
        float shadow = upperShadow * lowerShadow * sideFade;
        r *= shadow; g *= shadow; b *= shadow;

        // Curved cornea normal for wet, transparent lens highlights.
        float sx = lx / EyeSphereRadius;
        float sy = (ly + 2f) / EyeSphereRadius;
        float sr2 = sx * sx + sy * sy;
        float sz = sr2 < 1f ? (float)Math.Sqrt(1f - sr2) : 0.04f;
        Vector3 n = Normalize(new Vector3(sx, sy, sz));
        float ndh = Math.Max(0f, n.X * half.X + n.Y * half.Y + n.Z * half.Z);
        float spec = (float)(Math.Pow(ndh, 95f) * 0.75f + Math.Pow(ndh, 16f) * 0.14f);

        // Clear lens reflections: soft window highlight upper-left and a crisp core.
        float gx = lx + 66f;
        float gy = ly + 56f + 0.12f * gx;
        float soft1 = (float)Math.Exp(-(gx * gx / (2f * 34f * 34f) + gy * gy / (2f * 21f * 21f)));
        float sharp1 = (float)Math.Exp(-(gx * gx / (2f * 12f * 12f) + gy * gy / (2f * 8f * 8f)));
        float soft2 = (float)Math.Exp(-((lx - 78f) * (lx - 78f) / (2f * 26f * 26f) + (ly - 52f) * (ly - 52f) / (2f * 12f * 12f)));

        float fres = (float)Math.Pow(1f - n.Z, 2.6f);
        float glintR = soft1 * 128f + sharp1 * 170f + soft2 * 36f + spec * 170f + fres * 24f;
        float glintG = soft1 * 170f + sharp1 * 180f + soft2 * 66f + spec * 235f + fres * 42f;
        float glintB = soft1 * 215f + sharp1 * 210f + soft2 * 72f + spec * 220f + fres * 48f;

        // Dark contact line where the eyelid meets the eye.
        float inside = Math.Min(dU, dL);
        float edgeDark = Smooth(0f, 7f, inside);
        r *= 0.22f + 0.78f * edgeDark;
        g *= 0.22f + 0.78f * edgeDark;
        b *= 0.22f + 0.78f * edgeDark;

        r += glintR;
        g += glintG;
        b += glintB;
    }

    static void SaveJpeg(byte[] rgb, string path, long quality)
    {
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format24bppRgb))
        {
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
            byte[] row = new byte[bd.Stride];
            for (int y = 0; y < H; y++)
            {
                Array.Clear(row, 0, row.Length);
                int src = y * W * 3;
                for (int x = 0; x < W; x++)
                {
                    row[x * 3] = rgb[src + x * 3 + 2];
                    row[x * 3 + 1] = rgb[src + x * 3 + 1];
                    row[x * 3 + 2] = rgb[src + x * 3];
                }
                Marshal.Copy(row, 0, new IntPtr(bd.Scan0.ToInt64() + (long)y * bd.Stride), bd.Stride);
            }
            bmp.UnlockBits(bd);

            ImageCodecInfo codec = null;
            foreach (ImageCodecInfo c in ImageCodecInfo.GetImageEncoders())
            {
                if (c.FormatID == ImageFormat.Jpeg.Guid)
                    codec = c;
            }
            EncoderParameters ep = new EncoderParameters(1);
            ep.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, quality);
            bmp.Save(path, codec, ep);
        }
    }

    static void SavePngRgba(byte[] rgba, int w, int h, string path)
    {
        using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        {
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] row = new byte[bd.Stride];
            for (int y = 0; y < h; y++)
            {
                Array.Clear(row, 0, row.Length);
                int src = y * w * 4;
                for (int x = 0; x < w; x++)
                {
                    row[x * 4] = rgba[src + x * 4 + 2];
                    row[x * 4 + 1] = rgba[src + x * 4 + 1];
                    row[x * 4 + 2] = rgba[src + x * 4];
                    row[x * 4 + 3] = rgba[src + x * 4 + 3];
                }
                Marshal.Copy(row, 0, new IntPtr(bd.Scan0.ToInt64() + (long)y * bd.Stride), bd.Stride);
            }
            bmp.UnlockBits(bd);
            bmp.Save(path, ImageFormat.Png);
        }
    }

    // ---------- helpers ----------

    struct Voronoi
    {
        public float f1, f2, dx, dy;
        public int cx, cy;
    }

    static Voronoi FindVoronoi(float x, float y, int seed)
    {
        int ix = (int)Math.Floor(x);
        int iy = (int)Math.Floor(y);
        float f1 = 99f, f2 = 99f, bx = 0f, by = 0f;
        int bcx = 0, bcy = 0;
        for (int oy = -1; oy <= 1; oy++)
        {
            for (int ox = -1; ox <= 1; ox++)
            {
                int cx = ix + ox;
                int cy = iy + oy;
                float jx = 0.10f + 0.80f * Hash(cx, cy, seed);
                float jy = 0.10f + 0.80f * Hash(cx, cy, seed + 1);
                float px = cx + jx;
                float py = cy + jy;
                float ddx = px - x;
                float ddy = py - y;
                float d = (float)Math.Sqrt(ddx * ddx + ddy * ddy);
                if (d < f1)
                {
                    f2 = f1;
                    f1 = d;
                    bx = -ddx; by = -ddy;
                    bcx = cx; bcy = cy;
                }
                else if (d < f2)
                {
                    f2 = d;
                }
            }
        }
        Voronoi v;
        v.f1 = f1; v.f2 = f2; v.dx = bx; v.dy = by; v.cx = bcx; v.cy = bcy;
        return v;
    }

    static float Hash(int x, int y, int seed)
    {
        unchecked
        {
            uint h = (uint)(x * 374761393 + y * 668265263 + seed * 1442695041);
            h = (h ^ (h >> 13)) * 1274126177u;
            h ^= h >> 16;
            return (h & 0xFFFFFF) / 16777215f;
        }
    }

    static float ValueNoise(float x, float y, int seed)
    {
        int ix = (int)Math.Floor(x);
        int iy = (int)Math.Floor(y);
        float fx = x - ix;
        float fy = y - iy;
        fx = fx * fx * (3f - 2f * fx);
        fy = fy * fy * (3f - 2f * fy);
        float a = Hash(ix, iy, seed);
        float b = Hash(ix + 1, iy, seed);
        float c = Hash(ix, iy + 1, seed);
        float d = Hash(ix + 1, iy + 1, seed);
        return Lerp(Lerp(a, b, fx), Lerp(c, d, fx), fy);
    }

    static float Fbm(float x, float y, int seed)
    {
        // ValueNoise wraps integers as lattice points; keep frequencies moderate.
        float v = 0f;
        float amp = 0.5f;
        float norm = 0f;
        for (int o = 0; o < 4; o++)
        {
            v += amp * ValueNoise(x, y, seed + o * 7);
            norm += amp;
            x *= 2.03f;
            y *= 2.03f;
            amp *= 0.5f;
        }
        return v / norm;
    }

    static float Smooth(float a, float b, float x)
    {
        if (a == b)
            return x < a ? 0f : 1f;
        float t = Clamp((x - a) / (b - a), 0f, 1f);
        return t * t * (3f - 2f * t);
    }

    static float Clamp(float x, float a, float b)
    {
        return x < a ? a : (x > b ? b : x);
    }

    static float Lerp(float a, float b, float t)
    {
        return a + (b - a) * t;
    }

    static float Gauss(float x, float y, float sx, float sy)
    {
        float a = x / sx;
        float b = y / sy;
        return (float)Math.Exp(-(a * a + b * b));
    }

    static Vector3 Normalize(Vector3 v)
    {
        float l = (float)Math.Sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z);
        if (l < 1e-6f)
            return new Vector3(0f, 0f, 1f);
        return new Vector3(v.X / l, v.Y / l, v.Z / l);
    }

    static byte ToByte(float x)
    {
        int v = (int)Math.Round(x);
        if (v < 0) v = 0;
        if (v > 255) v = 255;
        return (byte)v;
    }

    struct Vector3
    {
        public float X, Y, Z;
        public Vector3(float x, float y, float z) { X = x; Y = y; Z = z; }
    }
}
