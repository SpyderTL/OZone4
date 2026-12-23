using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using System.Globalization;

namespace Rpi4Xr18Linux.Visualizations;

// Dark storm scene: a dead oak tree in silhouette, storm clouds moving in the sky,
// lightning while the music is loud, and a flock of crows. The crows sit on the
// tree when it is quiet and circle above it when the music is loud.
sealed class StormVisualization : IVisualization
{
    const int ScreenW = 1280;
    const int ScreenH = 720;
    const int CloudW = 2560;
    const int GroundY = 700;
    const float LoudThreshold = 0.40f;
    const float QuietThreshold = 0.35f;
    const float CloudBackSpeed = 9f;
    const float CloudFrontSpeed = 19f;
    const float QuietCloudFactor = 0.32f;
    const float TreePivotX = 648f;
    const float TreePivotY = 740f;
    const float FlashDuration = 0.6f;
    const float BoltDuration = 0.16f;
    const float LogoHold = 0.75f;
    const float LogoFade = 2f;
    const float LogoDuration = LogoHold + LogoFade;
    const float LogoWidth = 780f;
    const int CrowCount = 18;
    const int MaxLeaves = 44;
    const int MaxFlyers = 3;
    const float OrbitCenterX = 640f;
    const float OrbitCenterY = 185f;

    sealed class Crow
    {
        public Vector2 Perch;
        public Vector2 LastPosition;
        public float Delay;
        public float OrbitAngle;
        public float OrbitSpeed;
        public float OrbitRadiusX;
        public float OrbitRadiusY;
        public float OrbitOffsetX;
        public float OrbitOffsetY;
        public float Mix;
        public float FlapClock;
        public float FlapRate;
        public float GlideTimer;
        public float GlideOffset;
        public float GlidePeriod;
        public float FlapWindow;
        public bool Flapping;
        public float Scale;
        public bool PerchFlip;
        public bool FaceLeft;
    }

    sealed class Leaf
    {
        public bool Active;
        public Vector2 Pos;
        public float Vx;
        public float Vy;
        public float Phase;
        public float Rotation;
        public float RotSpeed;
        public float Tumble;
        public float TumblePhase;
        public float Scale;
        public int Frame;
    }

    sealed class Flyer
    {
        public bool Active;
        public int Frame;
        public Vector2 Pos;
        public float BaseY;
        public float Vx;
        public float Phase;
        public float BobAmp;
        public float Rotation;
        public float RotSpeed;
        public float Scale;
    }

    struct BoltSegment
    {
        public Vector2 A;
        public Vector2 B;
        public float Width;
    }

    static readonly Color[] WhitePixelData = { Color.White };

    readonly Crow[] crows = new Crow[CrowCount];
    readonly Leaf[] leaves = new Leaf[MaxLeaves];
    readonly Flyer[] flyers = new Flyer[MaxFlyers];
    readonly List<BoltSegment> bolt = new();
    Texture2D? sky;
    Texture2D? cloudsBack;
    Texture2D? cloudsFront;
    Texture2D? tree;
    Texture2D? crowSit;
    Texture2D? logo;
    Texture2D? pixel;
    readonly Texture2D[] crowFly = new Texture2D[3];
    readonly Texture2D[] leafFrames = new Texture2D[3];
    readonly Texture2D[] flyerFrames = new Texture2D[8];
    static readonly string[] FlyerFiles = { "fly_cow.png", "fly_house.png", "fly_duck.png", "fly_tractor.png", "fly_ufo.png", "fly_guitar.png", "fly_mic.png", "fly_drums.png" };
    static readonly float[] FlyerBaseScale = { 1.05f, 1.0f, 0.85f, 1.0f, 0.9f, 1.0f, 0.9f, 1.0f };
    SpriteBatch? spriteBatch;
    Random random = new(20261223);
    float elapsedSeconds;
    float leafSpawnTimer;
    float windLevel = QuietCloudFactor;
    float cloudBackPos;
    float cloudFrontPos;
    float logoAge = -1f;
    float logoCooldown;
    float logoScale;
    float flyerTimer;
    bool loud;
    float stateChangedAt;
    float nextStrike = 1.5f;
    float strikeAge;
    bool hasBolt;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        sky = LoadTexture(graphicsDevice, "storm_sky.png");
        cloudsBack = LoadTexture(graphicsDevice, "storm_clouds_back.png");
        cloudsFront = LoadTexture(graphicsDevice, "storm_clouds_front.png");
        tree = LoadTexture(graphicsDevice, "storm_tree.png");
        crowSit = LoadTexture(graphicsDevice, "crow_sit.png");
        logo = LoadTexture(graphicsDevice, "band_logo.png");
        logoScale = LogoWidth / logo.Width;
        for (int i = 0; i < crowFly.Length; i++)
            crowFly[i] = LoadTexture(graphicsDevice, $"crow_fly_{i}.png");
        for (int i = 0; i < leafFrames.Length; i++)
            leafFrames[i] = LoadTexture(graphicsDevice, $"leaf_{i}.png");
        for (int i = 0; i < MaxLeaves; i++)
            leaves[i] = new Leaf();
        for (int i = 0; i < flyerFrames.Length; i++)
            flyerFrames[i] = LoadTexture(graphicsDevice, FlyerFiles[i]);
        for (int i = 0; i < MaxFlyers; i++)
            flyers[i] = new Flyer();
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        Vector2[] perches = LoadPerches();
        random = new Random(20261223);
        logoCooldown = 42f + (float)random.NextDouble() * 18f;
        flyerTimer = 25f + (float)random.NextDouble() * 25f;
        for (int i = 0; i < CrowCount; i++)
        {
            Crow c = new()
            {
                Perch = perches[i % perches.Length],
                Delay = i * 0.11f + (float)random.NextDouble() * 0.25f,
                OrbitAngle = (float)(random.NextDouble() * Math.Tau),
                OrbitSpeed = 0.30f + (float)random.NextDouble() * 0.15f,
                OrbitRadiusX = 460f + (float)random.NextDouble() * 110f,
                OrbitRadiusY = 105f + (float)random.NextDouble() * 35f,
                OrbitOffsetX = ((float)random.NextDouble() - 0.5f) * 60f,
                OrbitOffsetY = ((float)random.NextDouble() - 0.5f) * 30f,
                FlapClock = (float)random.NextDouble() * 4f,
                FlapRate = 3.2f + (float)random.NextDouble() * 0.9f,
                GlidePeriod = 4.5f + (float)random.NextDouble() * 2.5f,
                GlideOffset = (float)random.NextDouble() * 6f,
                FlapWindow = 0.7f + (float)random.NextDouble() * 0.3f,
                Scale = 0.52f + (float)random.NextDouble() * 0.12f,
                PerchFlip = random.Next(2) == 0,
            };
            c.LastPosition = c.Perch;
            crows[i] = c;
        }
    }

    static Texture2D LoadTexture(GraphicsDevice graphicsDevice, string fileName)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Assets", fileName);
        using var stream = File.OpenRead(path);
        return Texture2D.FromStream(graphicsDevice, stream);
    }

    static Vector2[] LoadPerches()
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Assets", "storm_perches.txt");
        List<Vector2> list = new();
        foreach (string line in File.ReadAllLines(path))
        {
            string[] parts = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length < 2)
                continue;
            if (float.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out float x) &&
                float.TryParse(parts[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float y))
                list.Add(new Vector2(x, y));
        }
        if (list.Count == 0)
            list.Add(new Vector2(640f, 300f));
        return list.ToArray();
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;

        // Peak meter level across the mixer, from -100 dB (quiet) to 0 dB (loud).
        int peak = Meters.ValueMin;
        for (int i = 0; i < meters.Length; i++)
        {
            if (meters[i] > peak)
                peak = meters[i];
        }
        float level = (peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin);
        bool wasLoud = loud;
        if (loud)
        {
            if (level < QuietThreshold)
                loud = false;
        }
        else if (level >= LoudThreshold)
        {
            loud = true;
        }
        if (loud != wasLoud)
            stateChangedAt = elapsedSeconds;

        // Clouds move faster when the music is loud and slow down when it is quiet.
        float windTarget = loud ? 1f : QuietCloudFactor;
        windLevel += (windTarget - windLevel) * MathF.Min(1f, dt * 1.2f);
        cloudBackPos = (cloudBackPos + dt * CloudBackSpeed * windLevel) % CloudW;
        cloudFrontPos = (cloudFrontPos + dt * CloudFrontSpeed * windLevel) % CloudW;

        // Lightning every few seconds while the music is loud.
        if (loud && elapsedSeconds >= nextStrike)
        {
            StartStrike();
            nextStrike = elapsedSeconds + 8f + (float)random.NextDouble() * 10f;
        }
        if (!loud)
            nextStrike = MathF.Max(nextStrike, elapsedSeconds + 1.5f);

        if (hasBolt)
        {
            strikeAge += dt;
            if (strikeAge >= FlashDuration)
                hasBolt = false;
        }

        // The band logo flashes with a rare lightning strike, about once a minute.
        if (logoCooldown > 0f)
            logoCooldown -= dt;
        if (logoAge >= 0f)
        {
            logoAge += dt;
            if (logoAge >= LogoDuration)
                logoAge = -1f;
        }

        // Crows take off and land with a small delay between each bird.
        float desired = loud ? 1f : 0f;
        for (int i = 0; i < CrowCount; i++)
        {
            Crow c = crows[i];
            if (elapsedSeconds - stateChangedAt >= c.Delay)
            {
                if (c.Mix < desired)
                    c.Mix = MathF.Min(desired, c.Mix + dt / 1.6f);
                else if (c.Mix > desired)
                    c.Mix = MathF.Max(desired, c.Mix - dt / 1.9f);
            }
            if (c.Mix > 0.98f)
            {
                // Gliding crows flap in short bursts, then hold their wings still.
                c.GlideTimer += dt;
                float phase = (c.GlideTimer + c.GlideOffset) % c.GlidePeriod;
                c.Flapping = phase < c.FlapWindow;
                if (c.Flapping)
                    c.FlapClock += dt * c.FlapRate;
            }
            else if (c.Mix > 0.02f)
            {
                // Flap while taking off or landing.
                c.Flapping = true;
                c.FlapClock += dt * c.FlapRate;
            }
            else
            {
                c.Flapping = false;
            }
        }

        // Leaves blow across the screen while it is windy and loud.
        UpdateLeaves(dt);
        UpdateFlyers(dt);
    }

    void UpdateFlyers(float dt)
    {
        // Every minute or so a funny object blows past the camera.
        if (loud)
        {
            flyerTimer -= dt;
            if (flyerTimer <= 0f)
            {
                flyerTimer = 45f + (float)random.NextDouble() * 35f;
                SpawnFlyer();
            }
        }
        for (int i = 0; i < MaxFlyers; i++)
        {
            Flyer f = flyers[i];
            if (!f.Active)
                continue;
            f.Pos.X += f.Vx * dt;
            f.Pos.Y = f.BaseY + MathF.Sin(elapsedSeconds * 0.9f + f.Phase) * f.BobAmp;
            f.Rotation += f.RotSpeed * dt;
            if (f.Pos.X < -110f)
                f.Active = false;
        }
    }

    void SpawnFlyer()
    {
        Flyer? f = null;
        for (int i = 0; i < MaxFlyers; i++)
        {
            if (!flyers[i].Active)
            {
                f = flyers[i];
                break;
            }
        }
        if (f == null)
            return;
        f.Active = true;
        f.Frame = random.Next(flyerFrames.Length);
        f.BaseY = 90f + (float)random.NextDouble() * (ScreenH - 220f);
        f.Pos = new Vector2(ScreenW + 80f, f.BaseY);
        f.Vx = -(160f + (float)random.NextDouble() * 130f);
        f.Phase = (float)random.NextDouble() * MathF.Tau;
        f.BobAmp = 8f + (float)random.NextDouble() * 14f;
        f.Rotation = (float)random.NextDouble() * MathF.Tau;
        f.RotSpeed = (random.Next(2) == 0 ? -1f : 1f) * (1.2f + (float)random.NextDouble() * 1.9f);
        f.Scale = FlyerBaseScale[f.Frame] + (float)random.NextDouble() * 0.25f;
    }

    void UpdateLeaves(float dt)
    {
        if (loud)
        {
            leafSpawnTimer -= dt;
            if (leafSpawnTimer <= 0f)
            {
                leafSpawnTimer = 0.20f + (float)random.NextDouble() * 0.25f;
                SpawnLeaf();
            }
        }
        // Leaves blow a little faster while it is loud.
        float leafSpeed = 0.85f + 0.30f * windLevel;
        for (int i = 0; i < MaxLeaves; i++)
        {
            Leaf l = leaves[i];
            if (!l.Active)
                continue;
            float gust = 0.75f + 0.45f * MathF.Sin(elapsedSeconds * 1.3f + l.Phase);
            l.Pos.X += l.Vx * gust * leafSpeed * dt;
            l.Pos.Y += (l.Vy + MathF.Sin(elapsedSeconds * 2.6f + l.Phase) * 70f) * dt;
            l.Rotation += l.RotSpeed * dt;
            if (l.Pos.X < -40f || l.Pos.Y < -40f || l.Pos.Y > ScreenH + 40f)
                l.Active = false;
        }
    }

    void SpawnLeaf()
    {
        Leaf? l = null;
        for (int i = 0; i < MaxLeaves; i++)
        {
            if (!leaves[i].Active)
            {
                l = leaves[i];
                break;
            }
        }
        if (l == null)
            return;
        l.Active = true;
        l.Pos = new Vector2(ScreenW + 30f, 30f + (float)random.NextDouble() * (ScreenH - 80f));
        l.Vx = -(330f + (float)random.NextDouble() * 350f);
        l.Vy = -70f + (float)random.NextDouble() * 130f;
        l.Phase = (float)random.NextDouble() * MathF.Tau;
        l.Rotation = (float)random.NextDouble() * MathF.Tau;
        l.RotSpeed = ((float)random.NextDouble() - 0.5f) * 7f;
        l.Tumble = 2f + (float)random.NextDouble() * 4f;
        l.TumblePhase = (float)random.NextDouble() * MathF.Tau;
        l.Scale = 0.35f + (float)random.NextDouble() * 0.6f;
        l.Frame = random.Next(3);
    }

    void StartStrike()
    {
        hasBolt = true;
        strikeAge = 0f;
        bolt.Clear();
        if (logoCooldown <= 0f)
        {
            logoAge = 0f;
            logoCooldown = 55f + (float)random.NextDouble() * 20f;
        }

        float x0 = 160f + (float)random.NextDouble() * 960f;
        float x1 = x0 + ((float)random.NextDouble() - 0.5f) * 460f;
        x1 = Math.Clamp(x1, 90f, ScreenW - 90f);
        float y1 = 400f + (float)random.NextDouble() * 250f;
        List<Vector2> main = BuildBolt(new Vector2(x0, 8f), new Vector2(x1, y1), 6, 0.20f);
        for (int i = 0; i + 1 < main.Count; i++)
            bolt.Add(new BoltSegment { A = main[i], B = main[i + 1], Width = 3.0f });

        int branchCount = 1 + random.Next(2);
        for (int b = 0; b < branchCount; b++)
        {
            int idx = 4 + random.Next(Math.Max(1, main.Count - 8));
            if (idx >= main.Count - 1)
                idx = main.Count - 2;
            Vector2 p = main[idx];
            Vector2 dir = main[idx] - main[idx - 1];
            float side = random.Next(2) == 0 ? 1f : -1f;
            float ang = MathF.Atan2(dir.Y, dir.X) + side * (0.35f + (float)random.NextDouble() * 0.45f);
            float len = 80f + (float)random.NextDouble() * 150f;
            Vector2 bend = p + new Vector2(MathF.Cos(ang) * len, MathF.Sin(ang) * len);
            List<Vector2> sub = BuildBolt(p, bend, 4, 0.24f);
            for (int i = 0; i + 1 < sub.Count; i++)
                bolt.Add(new BoltSegment { A = sub[i], B = sub[i + 1], Width = 1.6f });
        }
    }

    List<Vector2> BuildBolt(Vector2 start, Vector2 end, int levels, float roughness)
    {
        List<Vector2> points = new() { start, end };
        float offset = Vector2.Distance(start, end) * roughness;
        for (int l = 0; l < levels; l++)
        {
            List<Vector2> next = new(points.Count * 2 - 1);
            for (int i = 0; i + 1 < points.Count; i++)
            {
                Vector2 a = points[i];
                Vector2 b = points[i + 1];
                Vector2 d = b - a;
                Vector2 perp = new(-d.Y, d.X);
                float pl = perp.Length();
                if (pl > 0.0001f)
                    perp /= pl;
                float jitter = ((float)random.NextDouble() * 2f - 1f) * offset;
                next.Add(a);
                next.Add((a + b) * 0.5f + perp * jitter);
            }
            next.Add(points[^1]);
            points = next;
            offset *= 0.55f;
        }
        return points;
    }

    static float FlashIntensity(float age)
    {
        if (age < 0f || age >= FlashDuration)
            return 0f;
        float decay = MathF.Exp(-age * 8f);
        float strobe = 0.62f + 0.38f * MathF.Cos(age * 95f);
        return decay * strobe;
    }

    static float WindAngle(float t)
    {
        return MathF.Sin(t * 0.55f) * 0.010f
            + MathF.Sin(t * 1.35f + 0.8f) * 0.0035f
            + MathF.Sin(t * 0.23f + 2f) * 0.004f;
    }

    static Vector2 RotateAround(Vector2 p, Vector2 pivot, float angle)
    {
        float dx = p.X - pivot.X;
        float dy = p.Y - pivot.Y;
        float c = MathF.Cos(angle);
        float s = MathF.Sin(angle);
        return new Vector2(pivot.X + dx * c - dy * s, pivot.Y + dx * s + dy * c);
    }

    static Vector2 OrbitPosition(Crow c, float t)
    {
        float a = c.OrbitAngle + t * c.OrbitSpeed;
        return new Vector2(
            OrbitCenterX + c.OrbitOffsetX + MathF.Cos(a) * c.OrbitRadiusX,
            OrbitCenterY + c.OrbitOffsetY + MathF.Sin(a) * c.OrbitRadiusY);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(Color.Black);
        if (spriteBatch == null)
            return;

        float treeAngle = WindAngle(elapsedSeconds);
        float flash = hasBolt ? FlashIntensity(strikeAge) : 0f;
        bool boltVisible = hasBolt && strikeAge < BoltDuration;

        // Sky and moving cloud layers.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(sky, Vector2.Zero, Color.White);
        // Clouds drift to the left, the same way as the wind-blown leaves.
        spriteBatch.Draw(cloudsBack, new Vector2(-cloudBackPos, 0f), Color.White);
        spriteBatch.Draw(cloudsBack, new Vector2(-cloudBackPos + CloudW, 0f), Color.White);
        spriteBatch.Draw(cloudsFront, new Vector2(-cloudFrontPos, 0f), Color.White);
        spriteBatch.Draw(cloudsFront, new Vector2(-cloudFrontPos + CloudW, 0f), Color.White);
        spriteBatch.End();

        // Lightning flash behind the tree, so the tree stays a dark silhouette.
        if (flash > 0f || boltVisible)
        {
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive);
            if (flash > 0f)
                spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, ScreenH), new Color(150, 175, 230) * (flash * 0.50f));
            if (boltVisible)
            {
                float ba = Math.Clamp(1f - strikeAge / BoltDuration, 0f, 1f);
                for (int i = 0; i < bolt.Count; i++)
                    DrawSegment(bolt[i].A, bolt[i].B, new Color(190, 210, 255) * (0.30f * ba), bolt[i].Width * 3.2f);
                for (int i = 0; i < bolt.Count; i++)
                    DrawSegment(bolt[i].A, bolt[i].B, new Color(235, 240, 255) * ba, bolt[i].Width);
            }
            spriteBatch.End();
        }

        // Tree, ground, and crows.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(tree, new Vector2(TreePivotX, TreePivotY), null, Color.White, treeAngle,
            new Vector2(TreePivotX, TreePivotY), 1f, SpriteEffects.None, 0f);
        spriteBatch.Draw(pixel, new Rectangle(0, GroundY, ScreenW, ScreenH - GroundY), new Color(4, 6, 10, 255));

        Vector2 pivot = new(TreePivotX, TreePivotY);
        for (int i = 0; i < CrowCount; i++)
        {
            Crow c = crows[i];
            Vector2 treePos = RotateAround(c.Perch, pivot, treeAngle);
            Vector2 orbitPos = OrbitPosition(c, elapsedSeconds);
            float m = c.Mix * c.Mix * (3f - 2f * c.Mix);
            Vector2 pos = Vector2.Lerp(treePos, orbitPos, m);
            pos.Y -= MathF.Sin(m * MathF.PI) * 120f;

            float dx = pos.X - c.LastPosition.X;
            if (MathF.Abs(dx) > 0.05f)
                c.FaceLeft = dx < 0f;
            c.LastPosition = pos;

            if (c.Mix <= 0.02f)
            {
                spriteBatch.Draw(crowSit, treePos, null, Color.White, treeAngle, new Vector2(48f, 68f), c.Scale,
                    c.PerchFlip ? SpriteEffects.FlipHorizontally : SpriteEffects.None, 0f);
            }
            else
            {
                int frame = 1;
                if (c.Flapping)
                {
                    int idx = ((int)c.FlapClock) & 3;
                    frame = idx == 3 ? 1 : idx;
                }
                spriteBatch.Draw(crowFly[frame], pos, null, Color.White, 0f, new Vector2(48f, 48f), c.Scale,
                    c.FaceLeft ? SpriteEffects.FlipHorizontally : SpriteEffects.None, 0f);
            }
        }

        // Foreground leaves tumble past the camera.
        for (int i = 0; i < MaxLeaves; i++)
        {
            Leaf l = leaves[i];
            if (!l.Active)
                continue;
            float tumble = MathF.Cos(elapsedSeconds * l.Tumble + l.TumblePhase);
            float sx = l.Scale * MathF.Max(0.3f, MathF.Abs(tumble));
            spriteBatch.Draw(leafFrames[l.Frame], l.Pos, null, Color.White, l.Rotation,
                new Vector2(32f, 32f), new Vector2(sx, l.Scale), SpriteEffects.None, 0f);
        }

        // Rare flying objects also tumble past in the wind.
        for (int i = 0; i < MaxFlyers; i++)
        {
            Flyer f = flyers[i];
            if (!f.Active)
                continue;
            spriteBatch.Draw(flyerFrames[f.Frame], f.Pos, null, Color.White, f.Rotation,
                new Vector2(64f, 64f), f.Scale, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Rare band logo flash, bright at the strike and faded out quickly.
        if (logo != null && logoAge >= 0f)
        {
            float a = logoAge < LogoHold ? 1f : MathF.Max(0f, 1f - (logoAge - LogoHold) / LogoFade);
            if (a > 0f)
            {
                spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
                spriteBatch.Draw(logo, new Vector2(ScreenW * 0.5f, ScreenH * 0.5f), null, Color.White * a, 0f,
                    new Vector2(logo.Width * 0.5f, logo.Height * 0.5f), logoScale, SpriteEffects.None, 0f);
                spriteBatch.End();
            }
        }
    }

    void DrawSegment(Vector2 a, Vector2 b, Color color, float width)
    {
        Vector2 d = b - a;
        float len = d.Length();
        if (len < 0.01f)
            return;
        spriteBatch!.Draw(pixel, a, null, color, MathF.Atan2(d.Y, d.X), new Vector2(0f, 0.5f),
            new Vector2(len, width), SpriteEffects.None, 0f);
    }

    public void Dispose()
    {
        sky?.Dispose();
        cloudsBack?.Dispose();
        cloudsFront?.Dispose();
        tree?.Dispose();
        crowSit?.Dispose();
        logo?.Dispose();
        pixel?.Dispose();
        for (int i = 0; i < crowFly.Length; i++)
            crowFly[i]?.Dispose();
        for (int i = 0; i < leafFrames.Length; i++)
            leafFrames[i]?.Dispose();
        for (int i = 0; i < flyerFrames.Length; i++)
            flyerFrames[i]?.Dispose();
        spriteBatch?.Dispose();
    }
}
