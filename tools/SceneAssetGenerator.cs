using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;

// Generates assets for keys 4-9:
// campfire (camp_scene), haunted house (haunted_scene, bat_fly_0..1,
// haunted_windows.txt), deep sea (sea_scene, shark, whale), space (space_station),
// ghost train (train_scene, train_loco, train_meta.txt), skeleton band
// (grave_scene, skel_*.png, skel_meta.txt), and shared glow/disc textures.
// Compile on Windows with the .NET Framework csc.exe and System.Drawing.dll.
static class SceneAssetGenerator
{
    const int W = 1280;
    const int H = 720;

    static void Main(string[] args)
    {
        string outDir = args.Length > 0 ? args[0] : ".";
        Directory.CreateDirectory(outDir);
        Console.WriteLine("glow...");
        BuildGlow(outDir);
        Console.WriteLine("campfire...");
        BuildCamp(outDir);
        Console.WriteLine("haunted house...");
        BuildHaunted(outDir);
        Console.WriteLine("deep sea...");
        BuildSea(outDir);
        BuildShark(outDir);
        BuildWhale(outDir);
        Console.WriteLine("space station...");
        BuildStation(outDir);
        Console.WriteLine("ghost train...");
        BuildTrain(outDir);
        Console.WriteLine("skeleton band...");
        BuildBand(outDir);
        Console.WriteLine("scene assets written to " + outDir);
    }

    // ---------- shared glow and disc ----------

    static void BuildGlow(string outDir)
    {
        int n = 256;
        byte[] glow = new byte[n * n * 4];
        byte[] disc = new byte[n * n * 4];
        for (int y = 0; y < n; y++)
        {
            for (int x = 0; x < n; x++)
            {
                float dx = (x + 0.5f) / n * 2f - 1f;
                float dy = (y + 0.5f) / n * 2f - 1f;
                float r = (float)Math.Sqrt(dx * dx + dy * dy);
                float ga = r >= 1f ? 0f : (float)Math.Pow(1f - r * r, 1.6f);
                float dc = 1f - Smooth(0.92f, 0.96f, r);
                int p = (y * n + x) * 4;
                glow[p] = 255; glow[p + 1] = 255; glow[p + 2] = 255;
                glow[p + 3] = ToByte(ga * 255f);
                disc[p] = 255; disc[p + 1] = 255; disc[p + 2] = 255;
                disc[p + 3] = ToByte(dc * 255f);
            }
        }
        SavePngRgba(glow, n, n, Path.Combine(outDir, "glow.png"));
        SavePngRgba(disc, n, n, Path.Combine(outDir, "disc.png"));
    }

    // ---------- key 4: campfire ----------

    static void BuildCamp(string outDir)
    {
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 4, 6, 10);
            using (Brush b = new SolidBrush(sil))
            {
                g.FillPolygon(b, new PointF[] {
                    new PointF(0, 610), new PointF(180, 585), new PointF(360, 600), new PointF(560, 610),
                    new PointF(760, 596), new PointF(960, 606), new PointF(1140, 588), new PointF(1280, 600),
                    new PointF(1280, 720), new PointF(0, 720) });
                DrawPine(g, b, 70, 700, 420, 150);
                DrawPine(g, b, 200, 705, 470, 170);
                DrawPine(g, b, 340, 700, 360, 130);
                DrawPine(g, b, 430, 710, 260, 100);
                DrawPine(g, b, 880, 700, 340, 120);
                DrawPine(g, b, 1000, 705, 460, 165);
                DrawPine(g, b, 1130, 710, 410, 145);
                DrawPine(g, b, 1230, 700, 330, 115);
            }
            bmp.Save(Path.Combine(outDir, "camp_scene.png"), ImageFormat.Png);
        }
    }

    static void DrawPine(Graphics g, Brush b, float x, float baseY, float height, float width)
    {
        g.FillRectangle(b, x - width * 0.045f, baseY - height * 0.16f, width * 0.09f, height * 0.18f);
        for (int k = 0; k < 3; k++)
        {
            float bottom = baseY - height * (0.12f + 0.25f * k);
            float top = bottom - height * 0.38f;
            float half = width * (0.5f - 0.13f * k);
            g.FillPolygon(b, new PointF[] { new PointF(x - half, bottom), new PointF(x, top), new PointF(x + half, bottom) });
        }
    }

    // ---------- key 5: haunted house ----------

    static void BuildHaunted(string outDir)
    {
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 4, 6, 11);
            using (Brush b = new SolidBrush(sil))
            using (Pen pen = new Pen(sil))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                // Hill.
                g.FillPolygon(b, new PointF[] {
                    new PointF(0, 650), new PointF(200, 620), new PointF(420, 560), new PointF(640, 540),
                    new PointF(860, 560), new PointF(1080, 615), new PointF(1280, 640),
                    new PointF(1280, 720), new PointF(0, 720) });
                // Bare trees behind the house.
                Rng rng = new Rng(4242u);
                BareTree(g, pen, rng, 150f, 665f, -1.45f, 170f, 18f, 4);
                BareTree(g, pen, rng, 1130f, 665f, -1.65f, 160f, 16f, 4);
                // Towers, chimney, main body and roofs.
                g.FillRectangle(b, 780, 350, 90, 230);
                g.FillPolygon(b, new PointF[] { new PointF(755, 360), new PointF(825, 235), new PointF(895, 360) });
                g.FillRectangle(b, 415, 320, 85, 260);
                g.FillPolygon(b, new PointF[] { new PointF(395, 330), new PointF(457, 205), new PointF(520, 330) });
                g.FillRectangle(b, 720, 298, 26, 66);
                g.FillRectangle(b, 470, 390, 340, 190);
                g.FillPolygon(b, new PointF[] { new PointF(440, 400), new PointF(640, 265), new PointF(840, 400) });
                g.FillPolygon(b, new PointF[] { new PointF(600, 500), new PointF(640, 468), new PointF(680, 500) });
            }
            bmp.Save(Path.Combine(outDir, "haunted_scene.png"), ImageFormat.Png);
        }
        // Window centers and sizes; the viewer lights them up.
        File.WriteAllLines(Path.Combine(outDir, "haunted_windows.txt"), new string[] {
            "457 400 34 48",
            "540 480 44 62",
            "640 480 44 62",
            "740 480 44 62",
            "825 400 36 52",
            "640 335 32 44" });
        SaveBat(Path.Combine(outDir, "bat_fly_0.png"), 0);
        SaveBat(Path.Combine(outDir, "bat_fly_1.png"), 1);
    }

    static void BareTree(Graphics g, Pen pen, Rng rng, float x, float y, float angle, float length, float width, int depth)
    {
        int steps = 4;
        float segLen = length / steps;
        float a = angle;
        float endW = Math.Max(1.2f, width * 0.68f);
        for (int i = 0; i < steps; i++)
        {
            a += (rng.Next() - 0.5f) * 0.30f / steps;
            float nx = x + (float)Math.Cos(a) * segLen;
            float ny = y + (float)Math.Sin(a) * segLen;
            pen.Width = width + (endW - width) * ((i + 0.5f) / steps);
            g.DrawLine(pen, x, y, nx, ny);
            x = nx; y = ny;
        }
        if (depth <= 0)
            return;
        float spread = 0.35f + 0.30f * rng.Next();
        BareTree(g, pen, rng, x, y, a - spread, length * 0.72f, endW, depth - 1);
        BareTree(g, pen, rng, x, y, a + spread, length * 0.70f, endW, depth - 1);
    }

    static void SaveBat(string path, int frame)
    {
        using (Bitmap bmp = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 5, 7, 11)))
            {
                g.FillEllipse(b, 26, 26, 12, 17);
                g.FillEllipse(b, 26, 18, 12, 12);
                g.FillPolygon(b, new PointF[] { new PointF(27, 20), new PointF(26, 12), new PointF(31, 19) });
                g.FillPolygon(b, new PointF[] { new PointF(37, 20), new PointF(38, 12), new PointF(33, 19) });
                if (frame == 0)
                {
                    g.FillPolygon(b, new PointF[] { new PointF(30, 32), new PointF(16, 18), new PointF(4, 6), new PointF(8, 18), new PointF(20, 30), new PointF(28, 38) });
                    g.FillPolygon(b, new PointF[] { new PointF(34, 32), new PointF(48, 18), new PointF(60, 6), new PointF(56, 18), new PointF(44, 30), new PointF(36, 38) });
                }
                else
                {
                    g.FillPolygon(b, new PointF[] { new PointF(30, 36), new PointF(16, 42), new PointF(2, 54), new PointF(12, 50), new PointF(24, 44), new PointF(30, 44) });
                    g.FillPolygon(b, new PointF[] { new PointF(34, 36), new PointF(48, 42), new PointF(62, 54), new PointF(52, 50), new PointF(40, 44), new PointF(34, 44) });
                }
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }

    // ---------- key 6: deep sea ----------

    static void BuildSea(string outDir)
    {
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 3, 7, 12);
            using (Brush b = new SolidBrush(sil))
            using (Pen pen = new Pen(sil))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                // Seabed.
                g.FillPolygon(b, new PointF[] {
                    new PointF(0, 660), new PointF(120, 640), new PointF(260, 655), new PointF(400, 645),
                    new PointF(560, 660), new PointF(720, 650), new PointF(880, 662), new PointF(1040, 648),
                    new PointF(1200, 660), new PointF(1280, 655), new PointF(1280, 720), new PointF(0, 720) });
                // Rocks.
                g.FillEllipse(b, 40, 612, 130, 62);
                g.FillEllipse(b, 220, 630, 100, 44);
                g.FillEllipse(b, 1040, 622, 140, 52);
                // Kelp.
                pen.Width = 10f;
                DrawKelp(g, pen, 110f, 668f, 175f, 0.0f);
                DrawKelp(g, pen, 180f, 664f, 130f, 1.3f);
                DrawKelp(g, pen, 260f, 662f, 205f, 2.4f);
                DrawKelp(g, pen, 1010f, 660f, 150f, 0.7f);
                DrawKelp(g, pen, 1120f, 664f, 195f, 1.9f);
                DrawKelp(g, pen, 1215f, 668f, 130f, 3.1f);
            }
            bmp.Save(Path.Combine(outDir, "sea_scene.png"), ImageFormat.Png);
        }
    }

    // Shark silhouette facing left (470x175).
    static void BuildShark(string outDir)
    {
        using (Bitmap bmp = new Bitmap(470, 175, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 6, 10, 16)))
            {
                // Body.
                PointF[] body = new PointF[] {
                    new PointF(10, 94), new PointF(58, 72), new PointF(140, 58), new PointF(240, 60),
                    new PointF(330, 74), new PointF(398, 90), new PointF(404, 98), new PointF(398, 106),
                    new PointF(330, 118), new PointF(240, 124), new PointF(150, 122), new PointF(70, 114),
                    new PointF(24, 106) };
                g.FillClosedCurve(b, body, FillMode.Winding, 0.45f);
                // Dorsal fin.
                g.FillPolygon(b, new PointF[] { new PointF(166, 66), new PointF(222, 4), new PointF(248, 64) });
                // Tail fin.
                g.FillPolygon(b, new PointF[] { new PointF(396, 94), new PointF(462, 12), new PointF(448, 62),
                    new PointF(420, 100), new PointF(452, 166), new PointF(430, 122), new PointF(398, 108) });
                // Pectoral, pelvic and anal fins.
                g.FillPolygon(b, new PointF[] { new PointF(176, 114), new PointF(212, 168), new PointF(258, 120) });
                g.FillPolygon(b, new PointF[] { new PointF(268, 120), new PointF(288, 148), new PointF(312, 122) });
                g.FillPolygon(b, new PointF[] { new PointF(330, 120), new PointF(346, 140), new PointF(366, 118) });
            }
            bmp.Save(Path.Combine(outDir, "shark.png"), ImageFormat.Png);
        }
    }

    // Whale silhouette facing left (760x260).
    static void BuildWhale(string outDir)
    {
        using (Bitmap bmp = new Bitmap(760, 260, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 6, 10, 16)))
            {
                // Body.
                PointF[] body = new PointF[] {
                    new PointF(14, 150), new PointF(60, 110), new PointF(180, 84), new PointF(360, 78),
                    new PointF(520, 90), new PointF(612, 108), new PointF(622, 128), new PointF(612, 150),
                    new PointF(500, 174), new PointF(360, 188), new PointF(200, 190), new PointF(70, 180),
                    new PointF(22, 166) };
                g.FillClosedCurve(b, body, FillMode.Winding, 0.45f);
                // Tail fluke seen from the side: horizontal, so it looks slim and flat.
                g.FillPolygon(b, new PointF[] { new PointF(606, 110), new PointF(660, 108), new PointF(712, 112),
                    new PointF(752, 122), new PointF(712, 136), new PointF(660, 146), new PointF(606, 150) });
                // Long pectoral flipper.
                g.FillPolygon(b, new PointF[] { new PointF(248, 176), new PointF(300, 184), new PointF(400, 234),
                    new PointF(472, 250), new PointF(430, 230), new PointF(330, 190), new PointF(272, 168) });
                // Small dorsal fin.
                g.FillPolygon(b, new PointF[] { new PointF(474, 86), new PointF(500, 64), new PointF(524, 88) });
            }
            bmp.Save(Path.Combine(outDir, "whale.png"), ImageFormat.Png);
        }
    }

    static void DrawKelp(Graphics g, Pen pen, float x, float baseY, float height, float phase)
    {
        int segs = 8;
        float px = x, py = baseY;
        for (int i = 1; i <= segs; i++)
        {
            float t = i / (float)segs;
            float nx = x + (float)Math.Sin(phase + t * 4.2f) * 18f * t;
            float ny = baseY - height * t;
            g.DrawLine(pen, px, py, nx, ny);
            px = nx; py = ny;
        }
    }

    // ---------- key 7: space station ----------

    static void BuildStation(string outDir)
    {
        using (Bitmap bmp = new Bitmap(260, 120, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color metal = Color.FromArgb(255, 128, 136, 150);
            Color light = Color.FromArgb(255, 168, 176, 190);
            Color panel = Color.FromArgb(255, 38, 68, 148);
            Color grid = Color.FromArgb(255, 78, 116, 204);
            using (Brush bm = new SolidBrush(metal))
            using (Brush bl = new SolidBrush(light))
            using (Brush bp = new SolidBrush(panel))
            using (Pen pm = new Pen(metal, 2f))
            using (Pen pg = new Pen(grid, 1.2f))
            {
                // Truss.
                g.FillRectangle(bm, 8, 56, 244, 8);
                // Solar panels with grid lines.
                int[] px = { 22, 22, 176, 176 };
                int[] py = { 16, 72, 16, 72 };
                for (int i = 0; i < 4; i++)
                {
                    g.FillRectangle(bp, px[i], py[i], 62, 32);
                    for (int k = 1; k < 4; k++)
                        g.DrawLine(pg, px[i] + k * 62 / 4, py[i], px[i] + k * 62 / 4, py[i] + 32);
                    g.DrawLine(pg, px[i], py[i] + 16, px[i] + 62, py[i] + 16);
                    g.DrawLine(pm, px[i] + 20, 58, px[i] + 20, py[i] > 40 ? py[i] : py[i] + 32);
                }
                // Central modules.
                g.FillRectangle(bl, 100, 44, 60, 32);
                g.FillEllipse(bm, 94, 44, 14, 32);
                g.FillEllipse(bm, 152, 44, 14, 32);
                // Dish and antenna.
                g.FillEllipse(bl, 220, 34, 22, 22);
                g.DrawLine(pg, 242, 45, 256, 45);
            }
            bmp.Save(Path.Combine(outDir, "space_station.png"), ImageFormat.Png);
        }
    }

    // ---------- key 8: ghost train ----------

    static void BuildTrain(string outDir)
    {
        // Bridge and hills silhouette (transparent sky).
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush hills = new SolidBrush(Color.FromArgb(255, 10, 15, 24)))
            using (Brush dark = new SolidBrush(Color.FromArgb(255, 3, 5, 9)))
            {
                g.FillPolygon(hills, new PointF[] {
                    new PointF(0, 610), new PointF(180, 575), new PointF(400, 598), new PointF(640, 582),
                    new PointF(880, 600), new PointF(1100, 578), new PointF(1280, 598),
                    new PointF(1280, 720), new PointF(0, 720) });
                // Viaduct deck and pillars.
                g.FillRectangle(dark, 0, 560, 1280, 32);
                for (int x = 60; x < 1280; x += 160)
                    g.FillRectangle(dark, x, 592, 44, 128);
                // Telegraph poles.
                g.FillRectangle(dark, 150, 420, 8, 140);
                g.FillRectangle(dark, 132, 432, 44, 5);
                g.FillRectangle(dark, 132, 446, 44, 5);
                g.FillRectangle(dark, 1080, 420, 8, 140);
                g.FillRectangle(dark, 1062, 432, 44, 5);
                g.FillRectangle(dark, 1062, 446, 44, 5);
            }
            bmp.Save(Path.Combine(outDir, "train_scene.png"), ImageFormat.Png);
        }

        // Locomotive and two cars, side view facing left (900x220).
        using (Bitmap bmp = new Bitmap(900, 220, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 4, 6, 10)))
            {
                // Cowcatcher and boiler.
                g.FillPolygon(b, new PointF[] { new PointF(16, 214), new PointF(54, 170), new PointF(54, 214) });
                g.FillRectangle(b, 46, 118, 222, 56);
                g.FillEllipse(b, 36, 118, 60, 56);
                // Smokestack with flared cap.
                g.FillPolygon(b, new PointF[] { new PointF(76, 50), new PointF(108, 50), new PointF(114, 118), new PointF(70, 118) });
                g.FillRectangle(b, 70, 44, 44, 10);
                // Steam dome.
                g.FillEllipse(b, 150, 94, 44, 28);
                // Cab and roof.
                g.FillPolygon(b, new PointF[] { new PointF(260, 62), new PointF(348, 62), new PointF(348, 174), new PointF(260, 174) });
                g.FillRectangle(b, 252, 52, 104, 12);
                // Frame.
                g.FillRectangle(b, 40, 172, 320, 12);
                // Wheels: small front, two big drivers.
                g.FillEllipse(b, 44, 164, 56, 56);
                g.FillEllipse(b, 98, 136, 84, 84);
                g.FillEllipse(b, 196, 136, 84, 84);
                // Car 1.
                g.FillRectangle(b, 368, 90, 240, 12);
                g.FillRectangle(b, 376, 100, 224, 84);
                g.FillEllipse(b, 388, 168, 52, 52);
                g.FillEllipse(b, 536, 168, 52, 52);
                // Car 2.
                g.FillRectangle(b, 616, 90, 240, 12);
                g.FillRectangle(b, 624, 100, 224, 84);
                g.FillEllipse(b, 636, 168, 52, 52);
                g.FillEllipse(b, 784, 168, 52, 52);
            }
            bmp.Save(Path.Combine(outDir, "train_loco.png"), ImageFormat.Png);
        }

        File.WriteAllLines(Path.Combine(outDir, "train_meta.txt"), new string[] {
            "chimney 92 50",
            "light 44 142",
            "ghost 300 104",
            "wheel 72 192 28",
            "wheel 140 178 42",
            "wheel 238 178 42",
            "wheel 414 194 26",
            "wheel 562 194 26",
            "wheel 662 194 26",
            "wheel 810 194 26" });
    }

    // ---------- key 9: skeleton band ----------

    static void BuildBand(string outDir)
    {
        // Graveyard silhouette.
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            Color sil = Color.FromArgb(255, 4, 6, 11);
            using (Brush b = new SolidBrush(sil))
            using (Pen pen = new Pen(sil))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                g.FillPolygon(b, new PointF[] {
                    new PointF(0, 640), new PointF(240, 620), new PointF(520, 632), new PointF(800, 624),
                    new PointF(1060, 634), new PointF(1280, 620), new PointF(1280, 720), new PointF(0, 720) });
                // Dead tree.
                Rng rng = new Rng(9191u);
                BareTree(g, pen, rng, 130f, 655f, -1.5f, 150f, 16f, 4);
                BareTree(g, pen, rng, 1180f, 655f, -1.6f, 130f, 13f, 4);
                // Tombstones.
                int[] tx = { 40, 100, 220, 330, 1090, 1160, 1230 };
                int[] tw = { 44, 34, 52, 38, 44, 34, 46 };
                int[] th = { 70, 86, 64, 92, 60, 84, 70 };
                for (int i = 0; i < tx.Length; i++)
                {
                    int x = tx[i], w = tw[i], h = th[i];
                    g.FillRectangle(b, x, 648 - h, w, h);
                    g.FillEllipse(b, x, 648 - h - w / 2, w, w);
                }
                // Cross.
                g.FillRectangle(b, 170, 592, 12, 66);
                g.FillRectangle(b, 154, 610, 44, 11);
                // Small fence along the ground.
                pen.Width = 3f;
                g.DrawLine(pen, 0f, 624f, 1280f, 624f);
                for (int x = 20; x < 1280; x += 36)
                    g.DrawLine(pen, x, 610f, x, 640f);
            }
            bmp.Save(Path.Combine(outDir, "grave_scene.png"), ImageFormat.Png);
        }

        SaveSkeleton(Path.Combine(outDir, "skel_guitar.png"), 0);
        SaveSkeleton(Path.Combine(outDir, "skel_bass.png"), 1);
        SaveSkeleton(Path.Combine(outDir, "skel_dance.png"), 2);
        SaveSkeleton(Path.Combine(outDir, "skel_drum.png"), 3);
        SaveArm(Path.Combine(outDir, "skel_arm.png"));
        File.WriteAllLines(Path.Combine(outDir, "skel_meta.txt"), new string[] {
            "guitar 98 98",
            "bass 100 98",
            "drum 130 150" });
    }

    static void Bone(Graphics g, Pen pen, float x1, float y1, float x2, float y2, float w)
    {
        pen.Width = w;
        pen.StartCap = LineCap.Round;
        pen.EndCap = LineCap.Round;
        g.DrawLine(pen, x1, y1, x2, y2);
    }

    static void SkelTorso(Graphics g, Brush b, Pen pen)
    {
        // Legs and feet.
        Bone(g, pen, 82, 176, 74, 222, 7);
        Bone(g, pen, 74, 222, 68, 262, 6);
        Bone(g, pen, 68, 264, 46, 270, 6);
        Bone(g, pen, 98, 176, 106, 222, 7);
        Bone(g, pen, 106, 222, 112, 262, 6);
        Bone(g, pen, 112, 264, 132, 270, 6);
        // Pelvis.
        g.FillEllipse(b, 71, 160, 38, 20);
        // Spine.
        Bone(g, pen, 90, 162, 90, 100, 8);
        // Ribs.
        for (int i = 0; i < 4; i++)
        {
            float y = 110 + i * 13;
            Bone(g, pen, 90, y, 68, y + 4, 5);
            Bone(g, pen, 68, y + 4, 77, y + 11, 4);
            Bone(g, pen, 90, y, 112, y + 4, 5);
            Bone(g, pen, 112, y + 4, 103, y + 11, 4);
        }
        // Shoulders, neck and skull.
        Bone(g, pen, 64, 98, 116, 98, 6);
        Bone(g, pen, 90, 66, 90, 98, 6);
        g.FillEllipse(b, 68, 20, 44, 44);
        g.FillRectangle(b, 78, 54, 24, 14);
    }

    static void SaveSkeleton(string path, int kind)
    {
        if (kind == 3)
        {
            // Drummer with kit (260x220).
            using (Bitmap bmp = new Bitmap(260, 220, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.FromArgb(0, 0, 0, 0));
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                using (Brush b = new SolidBrush(Color.FromArgb(255, 5, 7, 11)))
                using (Pen pen = new Pen(Color.FromArgb(255, 5, 7, 11)))
                {
                    // Cymbal stands.
                    Bone(g, pen, 52, 60, 40, 190, 4);
                    Bone(g, pen, 40, 190, 20, 206, 4);
                    Bone(g, pen, 40, 190, 58, 206, 4);
                    Bone(g, pen, 210, 52, 222, 192, 4);
                    Bone(g, pen, 222, 192, 238, 208, 4);
                    Bone(g, pen, 222, 192, 202, 208, 4);
                    // Cymbals.
                    RotatedEllipse(g, b, 52, 60, 62, 10, -10f);
                    RotatedEllipse(g, b, 210, 52, 64, 10, 8f);
                    // Skull, arms and sticks.
                    g.FillEllipse(b, 113, 12, 34, 34);
                    g.FillRectangle(b, 121, 42, 18, 9);
                    Bone(g, pen, 112, 50, 86, 32, 6);
                    Bone(g, pen, 86, 32, 98, 14, 5);
                    Bone(g, pen, 148, 50, 174, 32, 6);
                    Bone(g, pen, 174, 32, 164, 12, 5);
                    Bone(g, pen, 98, 14, 62, 4, 3.5f);
                    Bone(g, pen, 164, 12, 198, 2, 3.5f);
                    // Tom and kick drum.
                    g.FillEllipse(b, 95, 56, 70, 38);
                    g.FillEllipse(b, 75, 95, 110, 110);
                }
                bmp.Save(path, ImageFormat.Png);
            }
            return;
        }

        using (Bitmap bmp = new Bitmap(180, 280, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 5, 7, 11)))
            using (Pen pen = new Pen(Color.FromArgb(255, 5, 7, 11)))
            {
                if (kind == 2)
                {
                    // Dancing skeleton with both arms up.
                    Bone(g, pen, 82, 176, 60, 222, 7);
                    Bone(g, pen, 60, 222, 74, 264, 6);
                    Bone(g, pen, 74, 266, 52, 270, 6);
                    Bone(g, pen, 98, 176, 120, 214, 7);
                    Bone(g, pen, 120, 214, 104, 262, 6);
                    Bone(g, pen, 104, 266, 124, 270, 6);
                    g.FillEllipse(b, 71, 160, 38, 20);
                    Bone(g, pen, 90, 162, 90, 100, 8);
                    for (int i = 0; i < 4; i++)
                    {
                        float y = 110 + i * 13;
                        Bone(g, pen, 90, y, 68, y + 4, 5);
                        Bone(g, pen, 68, y + 4, 77, y + 11, 4);
                        Bone(g, pen, 90, y, 112, y + 4, 5);
                        Bone(g, pen, 112, y + 4, 103, y + 11, 4);
                    }
                    Bone(g, pen, 64, 98, 116, 98, 6);
                    Bone(g, pen, 90, 66, 90, 98, 6);
                    g.FillEllipse(b, 68, 20, 44, 44);
                    g.FillRectangle(b, 78, 54, 24, 14);
                    // Raised arms.
                    Bone(g, pen, 66, 98, 42, 72, 6);
                    Bone(g, pen, 42, 72, 54, 40, 5);
                    Bone(g, pen, 114, 98, 138, 68, 6);
                    Bone(g, pen, 138, 68, 126, 36, 5);
                    g.FillEllipse(b, 49, 32, 12, 12);
                    g.FillEllipse(b, 120, 28, 12, 12);
                }
                else
                {
                    SkelTorso(g, b, pen);
                    if (kind == 0)
                    {
                        // Back arm on the guitar neck.
                        Bone(g, pen, 68, 98, 104, 126, 6);
                        Bone(g, pen, 104, 126, 144, 120, 6);
                        // Guitar: body, neck, headstock.
                        RotatedEllipse(g, b, 104, 166, 68, 54, -22f);
                        Bone(g, pen, 120, 156, 170, 114, 11);
                        RotatedEllipse(g, b, 176, 108, 20, 12, -42f);
                    }
                    else
                    {
                        // Back arm on the bass neck.
                        Bone(g, pen, 68, 98, 112, 142, 6);
                        Bone(g, pen, 112, 142, 140, 120, 6);
                        // Bass: smaller body, long neck, headstock.
                        RotatedEllipse(g, b, 104, 170, 54, 46, -22f);
                        Bone(g, pen, 120, 160, 174, 68, 10);
                        RotatedEllipse(g, b, 178, 58, 20, 12, -62f);
                    }
                }
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }

    static void SaveArm(string path)
    {
        using (Bitmap bmp = new Bitmap(110, 44, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(0, 0, 0, 0));
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            using (Brush b = new SolidBrush(Color.FromArgb(255, 5, 7, 11)))
            using (Pen pen = new Pen(Color.FromArgb(255, 5, 7, 11)))
            {
                Bone(g, pen, 10, 22, 52, 16, 8);
                Bone(g, pen, 52, 16, 92, 24, 7);
                g.FillEllipse(b, 90, 17, 16, 14);
            }
            bmp.Save(path, ImageFormat.Png);
        }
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
