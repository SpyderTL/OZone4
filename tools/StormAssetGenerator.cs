using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;

// Generates the storm scene assets used by StormVisualization:
// storm_sky.png, storm_clouds_back.png, storm_clouds_front.png,
// storm_tree.png, storm_perches.txt, crow_sit.png, crow_fly_0..2.png.
// Compile on Windows with the .NET Framework csc.exe and System.Drawing.dll.
static class StormAssetGenerator
{
    const int W = 1280;
    const int H = 720;
    const int CloudW = 2560;
    const int CrowSize = 96;
    const int PerchCount = 18;

    static void Main(string[] args)
    {
        string outDir = args.Length > 0 ? args[0] : ".";
        Directory.CreateDirectory(outDir);

        Console.WriteLine("building sky...");
        BuildSky(Path.Combine(outDir, "storm_sky.png"));
        Console.WriteLine("building cloud layers...");
        BuildClouds(Path.Combine(outDir, "storm_clouds_back.png"), 6, 6, 311, 0.40f, 0.60f, 55, 69, 91, 130);
        BuildClouds(Path.Combine(outDir, "storm_clouds_front.png"), 10, 6, 521, 0.43f, 0.59f, 11, 15, 23, 185);
        Console.WriteLine("building tree...");
        BuildTree(outDir);
        Console.WriteLine("building crows, leaves and flying objects...");
        BuildCrows(outDir);
        BuildLeaves(outDir);
        BuildFlyers(outDir);
        Console.WriteLine("storm assets written to " + outDir);
    }

    static void BuildSky(string path)
    {
        byte[] rgba = new byte[W * H * 4];
        for (int y = 0; y < H; y++)
        {
            float ty = y / (float)(H - 1);
            // Soft horizon glow behind the tree.
            float d = (ty - 0.66f) / 0.24f;
            float glow = (float)Math.Exp(-d * d);
            for (int x = 0; x < W; x++)
            {
                float streak = Fbm(x * 0.004f, y * 0.011f, 61);
                float grain = (Hash(x, y, 67) - 0.5f) * 3f;
                float r = 10f + 24f * glow + 6f * ty + 10f * (streak - 0.5f);
                float g = 15f + 35f * glow + 9f * ty + 13f * (streak - 0.5f);
                float b = 24f + 52f * glow + 14f * ty + 18f * (streak - 0.5f);

                // Slight vignette toward the upper corners.
                float vx = (x - W * 0.5f) / (W * 0.72f);
                float vy = (y - H * 0.4f) / (H * 0.85f);
                float vig = 1f - 0.35f * Smooth(0.55f, 1.15f, (float)Math.Sqrt(vx * vx + vy * vy));
                r = r * vig + grain;
                g = g * vig + grain;
                b = b * vig + grain;

                int p = (y * W + x) * 4;
                rgba[p] = ToByte(r);
                rgba[p + 1] = ToByte(g);
                rgba[p + 2] = ToByte(b);
                rgba[p + 3] = 255;
            }
        }
        SavePngRgba(rgba, W, H, path);
    }

    static void BuildClouds(string path, int period, int octaves, int seed,
        float low, float high, int r, int g, int b, int maxAlpha)
    {
        byte[] rgba = new byte[CloudW * H * 4];
        for (int y = 0; y < H; y++)
        {
            // Flatter cells than wide ones make layered storm clouds.
            float v = (y / (float)CloudW) * 1.7f;
            float fade = 1f - Smooth(0.70f, 0.98f, y / (float)H);
            for (int x = 0; x < CloudW; x++)
            {
                float u = x / (float)CloudW;
                float d1 = FbmWrap(u, v, period, octaves, seed);
                float d2 = FbmWrap(u + 0.13f, v + 0.21f, period * 3, 4, seed + 101);
                float billow = 1f - Math.Abs(2f * d2 - 1f);
                float dens = d1 * 0.64f + billow * 0.36f;
                float cover = Smooth(low, high, dens) * fade;
                float shade = 0.72f + 0.5f * Smooth(low, high, dens);

                int p = (y * CloudW + x) * 4;
                rgba[p] = ToByte(r * shade);
                rgba[p + 1] = ToByte(g * shade);
                rgba[p + 2] = ToByte(b * shade);
                rgba[p + 3] = ToByte(cover * maxAlpha);
            }
        }
        SavePngRgba(rgba, CloudW, H, path);
    }

    static void BuildTree(string outDir)
    {
        List<float[]> candidates = new List<float[]>();
        Color sil = Color.FromArgb(255, 6, 8, 12);

        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            using (Pen pen = new Pen(sil))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;

                // Roots and trunk.
                pen.Width = 26f; g.DrawLine(pen, 640f, 706f, 554f, 736f);
                pen.Width = 10f; g.DrawLine(pen, 554f, 736f, 506f, 748f);
                pen.Width = 24f; g.DrawLine(pen, 662f, 706f, 772f, 738f);
                pen.Width = 9f; g.DrawLine(pen, 772f, 738f, 824f, 748f);
                pen.Width = 18f; g.DrawLine(pen, 646f, 712f, 604f, 744f);
                pen.Width = 16f; g.DrawLine(pen, 660f, 712f, 700f, 746f);

                float[] px = { 660f, 648f, 632f, 633f, 646f, 653f, 650f };
                float[] py = { 756f, 704f, 640f, 580f, 516f, 462f, 420f };
                float[] pw = { 98f, 86f, 74f, 64f, 56f, 48f, 40f };
                for (int i = 0; i + 1 < px.Length; i++)
                {
                    pen.Width = (pw[i] + pw[i + 1]) * 0.5f;
                    g.DrawLine(pen, px[i], py[i], px[i + 1], py[i + 1]);
                }

                // Main limbs.
                Rng rng = new Rng(20261223u);
                Branch(g, pen, rng, candidates, 646f, 468f, -2.42f, 170f, 38f, 4);
                Branch(g, pen, rng, candidates, 656f, 468f, -0.72f, 154f, 38f, 4);
                Branch(g, pen, rng, candidates, 650f, 430f, -1.92f, 104f, 30f, 4);
                Branch(g, pen, rng, candidates, 654f, 430f, -1.18f, 108f, 30f, 4);
                Branch(g, pen, rng, candidates, 650f, 415f, -1.52f, 80f, 28f, 4);
            }

            bmp.Save(Path.Combine(outDir, "storm_tree.png"), ImageFormat.Png);
        }

        List<float[]> perches = SelectPerches(candidates, PerchCount);
        using (StreamWriter sw = new StreamWriter(Path.Combine(outDir, "storm_perches.txt")))
        {
            for (int i = 0; i < perches.Count; i++)
            {
                sw.WriteLine(perches[i][0].ToString("0.#", CultureInfo.InvariantCulture) + " " +
                    perches[i][1].ToString("0.#", CultureInfo.InvariantCulture));
            }
        }
        Console.WriteLine("wrote " + perches.Count + " perch points");
    }

    static void Branch(Graphics g, Pen pen, Rng rng, List<float[]> perches,
        float x, float y, float angle, float length, float width, int depth)
    {
        int steps = 5;
        float segLen = length / steps;
        float bend = (rng.Next() - 0.5f) * 0.55f;
        float a = angle;
        float cx = x, cy = y;
        float endW = Math.Max(1.0f, width * 0.66f);
        for (int i = 0; i < steps; i++)
        {
            a += bend / steps + (rng.Next() - 0.5f) * 0.08f;
            float nx = cx + (float)Math.Cos(a) * segLen;
            float ny = cy + (float)Math.Sin(a) * segLen;
            pen.Width = width + (endW - width) * ((i + 0.5f) / steps);
            g.DrawLine(pen, cx, cy, nx, ny);
            cx = nx; cy = ny;
        }

        if (depth <= 1 && endW >= 2.0f && endW <= 11f &&
            cx > 170f && cx < 1110f && cy > 90f && cy < 540f)
        {
            perches.Add(new float[] { cx, cy, a });
        }

        if (depth <= 0 || width < 1.7f)
        {
            int twigs = 2 + (int)(rng.Next() * 2f);
            for (int t = 0; t < twigs; t++)
            {
                float ta = a + (rng.Next() - 0.5f) * 1.5f;
                float tl = 10f + rng.Next() * 22f;
                float ex = cx + (float)Math.Cos(ta) * tl;
                float ey = cy + (float)Math.Sin(ta) * tl;
                pen.Width = 1.05f;
                g.DrawLine(pen, cx, cy, ex, ey);
            }
            return;
        }

        float spread = 0.22f + 0.20f * rng.Next();
        Branch(g, pen, rng, perches, cx, cy, a - spread, length * (0.70f + 0.10f * rng.Next()), endW, depth - 1);
        Branch(g, pen, rng, perches, cx, cy, a + spread, length * (0.68f + 0.10f * rng.Next()), endW, depth - 1);
        if (rng.Next() < 0.55f)
            Branch(g, pen, rng, perches, cx, cy, a + (rng.Next() - 0.5f) * 0.35f, length * 0.60f, endW * 0.85f, depth - 1);
    }

    static List<float[]> SelectPerches(List<float[]> candidates, int count)
    {
        Rng rng = new Rng(777u);
        for (int i = candidates.Count - 1; i > 0; i--)
        {
            int j = (int)(rng.Next() * (i + 1));
            float[] tmp = candidates[i];
            candidates[i] = candidates[j];
            candidates[j] = tmp;
        }

        List<float[]> picked = new List<float[]>();
        for (int i = 0; i < candidates.Count && picked.Count < count; i++)
        {
            float[] c = candidates[i];
            bool ok = true;
            for (int k = 0; k < picked.Count; k++)
            {
                float dx = c[0] - picked[k][0];
                float dy = c[1] - picked[k][1];
                if (dx * dx + dy * dy < 30f * 30f)
                {
                    ok = false;
                    break;
                }
            }
            if (ok)
                picked.Add(c);
        }
        return picked;
    }

    static void BuildCrows(string outDir)
    {
        SaveCrow(Path.Combine(outDir, "crow_sit.png"), -1);
        SaveCrow(Path.Combine(outDir, "crow_fly_0.png"), 0);
        SaveCrow(Path.Combine(outDir, "crow_fly_1.png"), 1);
        SaveCrow(Path.Combine(outDir, "crow_fly_2.png"), 2);
    }

    static void SaveCrow(string path, int frame)
    {
        using (Bitmap bmp = new Bitmap(CrowSize, CrowSize, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 5, 7, 11)))
            {
                if (frame < 0)
                    DrawSit(g, b);
                else
                    DrawFly(g, b, frame);
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static void RotatedEllipse(Graphics g, Brush b, float cx, float cy, float w, float h, float angleDeg)
    {
        using (GraphicsPath p = new GraphicsPath())
        {
            p.AddEllipse(cx - w * 0.5f, cy - h * 0.5f, w, h);
            using (Matrix m = new Matrix())
            {
                m.RotateAt(angleDeg, new PointF(cx, cy));
                p.Transform(m);
            }
            g.FillPath(b, p);
        }
    }

    static void DrawSit(Graphics g, Brush b)
    {
        // Tail.
        g.FillPolygon(b, new PointF[] { new PointF(34, 56), new PointF(8, 68), new PointF(10, 74), new PointF(38, 63) });
        // Body, tilted up to the head.
        RotatedEllipse(g, b, 45, 54, 36, 23, -28f);
        // Neck and head.
        g.FillPolygon(b, new PointF[] { new PointF(46, 42), new PointF(58, 32), new PointF(67, 44), new PointF(52, 53) });
        g.FillEllipse(b, 52, 28, 19, 19);
        // Beak.
        g.FillPolygon(b, new PointF[] { new PointF(68, 34), new PointF(84, 38), new PointF(69, 42) });
        // Legs and feet.
        using (Pen leg = new Pen(Color.FromArgb(255, 5, 7, 11), 2.2f))
        {
            leg.StartCap = LineCap.Round;
            leg.EndCap = LineCap.Round;
            g.DrawLine(leg, 46f, 64f, 45f, 73f);
            g.DrawLine(leg, 41f, 74f, 50f, 74f);
            g.DrawLine(leg, 55f, 62f, 55f, 72f);
            g.DrawLine(leg, 51f, 73f, 60f, 73f);
        }
    }

    static void DrawFly(Graphics g, Brush b, int frame)
    {
        // Tail.
        g.FillPolygon(b, new PointF[] { new PointF(35, 47), new PointF(14, 44), new PointF(11, 50), new PointF(34, 54) });
        // Body.
        RotatedEllipse(g, b, 48, 50, 32, 13, -6f);
        // Head and beak.
        g.FillEllipse(b, 55, 41, 13, 13);
        g.FillPolygon(b, new PointF[] { new PointF(67, 44), new PointF(82, 48), new PointF(67, 51) });

        if (frame == 0)
        {
            // Wings up.
            g.FillPolygon(b, new PointF[] { new PointF(46, 49), new PointF(37, 31), new PointF(24, 12), new PointF(11, 2), new PointF(13, 14), new PointF(22, 27), new PointF(34, 43), new PointF(43, 52) });
            g.FillPolygon(b, new PointF[] { new PointF(50, 49), new PointF(57, 33), new PointF(68, 14), new PointF(82, 3), new PointF(78, 16), new PointF(69, 30), new PointF(58, 44), new PointF(52, 52) });
        }
        else if (frame == 1)
        {
            // Wings mid.
            g.FillPolygon(b, new PointF[] { new PointF(46, 49), new PointF(33, 45), new PointF(14, 41), new PointF(2, 33), new PointF(4, 25), new PointF(20, 27), new PointF(35, 34), new PointF(45, 43), new PointF(47, 50) });
            g.FillPolygon(b, new PointF[] { new PointF(50, 49), new PointF(62, 46), new PointF(80, 42), new PointF(94, 34), new PointF(92, 26), new PointF(77, 28), new PointF(63, 35), new PointF(53, 43), new PointF(51, 50) });
        }
        else
        {
            // Wings down.
            g.FillPolygon(b, new PointF[] { new PointF(46, 52), new PointF(36, 61), new PointF(22, 74), new PointF(8, 86), new PointF(22, 82), new PointF(37, 69), new PointF(46, 58) });
            g.FillPolygon(b, new PointF[] { new PointF(50, 52), new PointF(60, 61), new PointF(76, 74), new PointF(90, 86), new PointF(75, 82), new PointF(61, 69), new PointF(52, 58) });
        }
    }

    static void BuildLeaves(string outDir)
    {
        SaveLeaf(Path.Combine(outDir, "leaf_0.png"), 0);
        SaveLeaf(Path.Combine(outDir, "leaf_1.png"), 1);
        SaveLeaf(Path.Combine(outDir, "leaf_2.png"), 2);
    }

    static void SaveLeaf(string path, int shape)
    {
        using (Bitmap bmp = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 5, 7, 11);
            using (Brush b = new SolidBrush(sil))
            using (Pen stem = new Pen(sil, 2.2f))
            {
                stem.StartCap = LineCap.Round;
                stem.EndCap = LineCap.Round;
                if (shape == 0)
                {
                    // Lobed oak leaf.
                    g.FillPolygon(b, new PointF[] {
                        new PointF(12, 32), new PointF(15, 25), new PointF(21, 21), new PointF(19, 27),
                        new PointF(26, 25), new PointF(24, 17), new PointF(33, 15), new PointF(31, 22),
                        new PointF(39, 21), new PointF(37, 12), new PointF(46, 13), new PointF(43, 22),
                        new PointF(51, 22), new PointF(49, 15), new PointF(57, 19), new PointF(61, 32),
                        new PointF(57, 45), new PointF(49, 49), new PointF(51, 42), new PointF(43, 42),
                        new PointF(46, 51), new PointF(37, 52), new PointF(39, 43), new PointF(31, 44),
                        new PointF(33, 49), new PointF(24, 48), new PointF(26, 40), new PointF(19, 38),
                        new PointF(21, 43), new PointF(15, 39) });
                    g.DrawLine(stem, 4f, 33f, 13f, 32f);
                }
                else if (shape == 1)
                {
                    // Oval leaf with a pointed tip.
                    g.FillPolygon(b, new PointF[] {
                        new PointF(8, 32), new PointF(14, 24), new PointF(22, 18), new PointF(32, 15),
                        new PointF(42, 16), new PointF(51, 21), new PointF(57, 27), new PointF(60, 32),
                        new PointF(57, 37), new PointF(51, 43), new PointF(42, 48), new PointF(32, 49),
                        new PointF(22, 46), new PointF(14, 40) });
                    g.DrawLine(stem, 3f, 32f, 9f, 32f);
                }
                else
                {
                    // Narrow curled leaf.
                    g.FillPolygon(b, new PointF[] {
                        new PointF(10, 35), new PointF(16, 28), new PointF(24, 22), new PointF(34, 18),
                        new PointF(45, 16), new PointF(54, 17), new PointF(61, 21), new PointF(55, 24),
                        new PointF(46, 23), new PointF(36, 24), new PointF(27, 28), new PointF(19, 33),
                        new PointF(13, 39) });
                    g.DrawLine(stem, 4f, 35f, 11f, 36f);
                }
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static void BuildFlyers(string outDir)
    {
        SaveFlyer(Path.Combine(outDir, "fly_cow.png"), 0);
        SaveFlyer(Path.Combine(outDir, "fly_house.png"), 1);
        SaveFlyer(Path.Combine(outDir, "fly_duck.png"), 2);
        SaveFlyer(Path.Combine(outDir, "fly_tractor.png"), 3);
        SaveFlyer(Path.Combine(outDir, "fly_ufo.png"), 4);
        SaveFlyer(Path.Combine(outDir, "fly_guitar.png"), 5);
        SaveFlyer(Path.Combine(outDir, "fly_mic.png"), 6);
        SaveFlyer(Path.Combine(outDir, "fly_drums.png"), 7);
    }

    static void SaveFlyer(string path, int kind)
    {
        using (Bitmap bmp = new Bitmap(128, 128, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 5, 7, 11);
            using (Brush b = new SolidBrush(sil))
            using (Pen pen = new Pen(sil, 4f))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                if (kind == 0)
                    DrawCow(g, b, pen);
                else if (kind == 1)
                    DrawHouse(g, b, pen);
                else if (kind == 2)
                    DrawDuck(g, b, pen);
                else if (kind == 3)
                    DrawTractor(g, b, pen);
                else if (kind == 4)
                    DrawUfo(g, b, pen);
                else if (kind == 5)
                    DrawGuitar(g, b, pen);
                else if (kind == 6)
                    DrawMic(g, b, pen);
                else
                    DrawDrums(g, b, pen);
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static void DrawCow(Graphics g, Brush b, Pen pen)
    {
        // Tail with a tuft.
        pen.Width = 4f;
        g.DrawLine(pen, 22f, 54f, 15f, 70f);
        g.DrawLine(pen, 15f, 70f, 14f, 84f);
        g.FillEllipse(b, 8, 82, 12, 16);
        // Udder.
        g.FillEllipse(b, 48, 84, 20, 13);
        // Legs with hooves.
        g.FillPolygon(b, new PointF[] { new PointF(24, 80), new PointF(36, 80), new PointF(32, 102), new PointF(34, 112), new PointF(22, 112), new PointF(22, 100) });
        g.FillPolygon(b, new PointF[] { new PointF(38, 82), new PointF(50, 82), new PointF(46, 104), new PointF(48, 112), new PointF(36, 112), new PointF(36, 102) });
        g.FillPolygon(b, new PointF[] { new PointF(64, 82), new PointF(76, 82), new PointF(74, 104), new PointF(76, 112), new PointF(64, 112), new PointF(62, 102) });
        g.FillPolygon(b, new PointF[] { new PointF(78, 80), new PointF(90, 80), new PointF(88, 102), new PointF(90, 112), new PointF(78, 112), new PointF(76, 102) });
        // Rump, barrel and chest.
        g.FillEllipse(b, 18, 46, 38, 40);
        g.FillEllipse(b, 30, 48, 52, 38);
        g.FillEllipse(b, 60, 44, 34, 44);
        // Neck.
        g.FillPolygon(b, new PointF[] { new PointF(74, 48), new PointF(88, 38), new PointF(98, 44), new PointF(88, 62) });
        // Head, muzzle and jaw.
        RotatedEllipse(g, b, 96, 48, 32, 22, 18f);
        g.FillEllipse(b, 104, 51, 18, 14);
        g.FillEllipse(b, 92, 54, 16, 12);
        // Ear.
        g.FillPolygon(b, new PointF[] { new PointF(88, 43), new PointF(70, 36), new PointF(72, 30), new PointF(90, 37) });
        // Curved horns.
        g.FillPolygon(b, new PointF[] { new PointF(86, 38), new PointF(80, 22), new PointF(88, 18), new PointF(94, 35) });
        g.FillPolygon(b, new PointF[] { new PointF(97, 36), new PointF(106, 18), new PointF(114, 20), new PointF(104, 40) });
        // Cow bell under the neck.
        g.FillPolygon(b, new PointF[] { new PointF(78, 78), new PointF(88, 78), new PointF(91, 90), new PointF(75, 90) });
    }

    static void DrawHouse(Graphics g, Brush b, Pen pen)
    {
        // Chimney, walls, roof.
        g.FillPolygon(b, new PointF[] { new PointF(82, 52), new PointF(82, 30), new PointF(96, 30), new PointF(96, 54) });
        g.FillRectangle(b, 24, 58, 80, 46);
        g.FillPolygon(b, new PointF[] { new PointF(12, 62), new PointF(64, 22), new PointF(116, 62) });
        // Small porch step.
        g.FillRectangle(b, 50, 100, 28, 8);
    }

    static void DrawDuck(Graphics g, Brush b, Pen pen)
    {
        // Tail, body, head, beak.
        g.FillPolygon(b, new PointF[] { new PointF(28, 68), new PointF(10, 50), new PointF(42, 74) });
        g.FillEllipse(b, 24, 64, 70, 44);
        g.FillEllipse(b, 66, 34, 34, 34);
        g.FillPolygon(b, new PointF[] { new PointF(96, 46), new PointF(118, 52), new PointF(96, 58) });
    }

    static void DrawTractor(Graphics g, Brush b, Pen pen)
    {
        // Exhaust, cab and roof.
        pen.Width = 4f;
        g.DrawLine(pen, 86f, 34f, 86f, 20f);
        g.FillRectangle(b, 62, 34, 30, 26);
        g.FillRectangle(b, 58, 30, 38, 7);
        // Body.
        g.FillPolygon(b, new PointF[] {
            new PointF(28, 62), new PointF(62, 56), new PointF(62, 74), new PointF(90, 74),
            new PointF(98, 66), new PointF(98, 82), new PointF(44, 82), new PointF(28, 74) });
        // Wheels.
        g.FillEllipse(b, 22, 66, 46, 46);
        g.FillEllipse(b, 82, 78, 28, 28);
    }

    static void DrawUfo(Graphics g, Brush b, Pen pen)
    {
        // Dome.
        List<PointF> dome = new List<PointF>();
        for (int i = 0; i <= 14; i++)
        {
            double a = Math.PI + Math.PI * i / 14.0;
            dome.Add(new PointF(64f + (float)Math.Cos(a) * 22f, 60f + (float)Math.Sin(a) * 26f));
        }
        g.FillPolygon(b, dome.ToArray());
        // Antenna.
        pen.Width = 3f;
        g.DrawLine(pen, 64f, 34f, 64f, 26f);
        g.FillEllipse(b, 59, 19, 10, 10);
        // Saucer and lower bump.
        g.FillEllipse(b, 18, 52, 92, 24);
        g.FillEllipse(b, 46, 68, 36, 14);
    }

    static void DrawGuitar(Graphics g, Brush b, Pen pen)
    {
        // Body (two overlapping bouts), neck and headstock.
        g.FillEllipse(b, 14, 40, 48, 48);
        g.FillEllipse(b, 34, 46, 40, 36);
        g.FillPolygon(b, new PointF[] { new PointF(58, 60), new PointF(108, 61), new PointF(108, 67), new PointF(58, 68) });
        g.FillPolygon(b, new PointF[] { new PointF(106, 56), new PointF(124, 52), new PointF(126, 74), new PointF(106, 72) });
    }

    static void DrawMic(Graphics g, Brush b, Pen pen)
    {
        // Handle, collar and grille ball.
        g.FillPolygon(b, new PointF[] { new PointF(54, 72), new PointF(74, 72), new PointF(70, 118), new PointF(58, 118) });
        g.FillRectangle(b, 48, 64, 32, 9);
        g.FillEllipse(b, 42, 20, 44, 46);
    }

    static void DrawDrums(Graphics g, Brush b, Pen pen)
    {
        // Cymbal stands and legs.
        pen.Width = 3f;
        g.DrawLine(pen, 105f, 30f, 105f, 90f);
        g.DrawLine(pen, 105f, 90f, 93f, 105f);
        g.DrawLine(pen, 105f, 90f, 117f, 105f);
        g.DrawLine(pen, 105f, 90f, 105f, 107f);
        g.DrawLine(pen, 43f, 30f, 43f, 56f);
        g.DrawLine(pen, 43f, 30f, 32f, 56f);
        g.DrawLine(pen, 43f, 30f, 54f, 56f);
        // Cymbals.
        g.FillEllipse(b, 86, 25, 38, 9);
        g.FillEllipse(b, 28, 25, 30, 8);
        // Snare (left), tom (top) and kick drum.
        g.FillEllipse(b, 10, 58, 32, 16);
        g.FillEllipse(b, 46, 34, 34, 22);
        g.FillEllipse(b, 26, 58, 60, 60);
        // Snare stand.
        pen.Width = 2.5f;
        g.DrawLine(pen, 26f, 74f, 26f, 104f);
        g.DrawLine(pen, 26f, 104f, 14f, 114f);
        g.DrawLine(pen, 26f, 104f, 38f, 114f);
    }

    // ---------- helpers ----------

    sealed class Rng
    {
        uint state;
        public Rng(uint seed) { state = seed == 0u ? 1u : seed; }
        public float Next()
        {
            unchecked
            {
                state ^= state << 13;
                state ^= state >> 17;
                state ^= state << 5;
                return (state & 0xFFFFFF) / 16777216f;
            }
        }
    }

    static int Mod(int x, int m)
    {
        int r = x % m;
        return r < 0 ? r + m : r;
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

    static float ValueNoiseWrap(float x, float y, int periodX, int seed)
    {
        int ix = (int)Math.Floor(x);
        int iy = (int)Math.Floor(y);
        float fx = x - ix;
        float fy = y - iy;
        fx = fx * fx * (3f - 2f * fx);
        fy = fy * fy * (3f - 2f * fy);
        int x0 = Mod(ix, periodX);
        int x1 = Mod(ix + 1, periodX);
        float a = Hash(x0, iy, seed);
        float b = Hash(x1, iy, seed);
        float c = Hash(x0, iy + 1, seed);
        float d = Hash(x1, iy + 1, seed);
        return Lerp(Lerp(a, b, fx), Lerp(c, d, fx), fy);
    }

    static float FbmWrap(float u, float v, int basePeriod, int octaves, int seed)
    {
        float val = 0f;
        float amp = 0.5f;
        float norm = 0f;
        int p = basePeriod;
        for (int o = 0; o < octaves; o++)
        {
            val += amp * ValueNoiseWrap(u * p, v * p, p, seed + o * 13);
            norm += amp;
            amp *= 0.5f;
            p *= 2;
        }
        return val / norm;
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

    static byte ToByte(float x)
    {
        int v = (int)Math.Round(x);
        if (v < 0) v = 0;
        if (v > 255) v = 255;
        return (byte)v;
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
}
