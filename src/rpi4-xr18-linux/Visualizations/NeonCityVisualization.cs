using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key I: neon cyberpunk city in the rain. Rain falls, neon signs pulse with the
// meters and wet road reflections glow while the music is loud.
sealed class NeonCityVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int DropCount = 220;
    const int SignCount = 6;
    const int ColorStreakCount = 4;
    const float Focal = 520f;
    const int StreakLinks = 7;
    const float StreakLinkStep = 0.1f;
    // Every chain travels at the same fixed speed.
    const float StreakSpeed = 3.0f;
    // Road plane matched to the city photo. The vanishing point is where the
    // curb lines meet in the photo, and the road edges have a slope of about
    // 3.4 pixels sideways per pixel below the vanishing point.
    const float FarZ = 26f;
    const float VanishX = 650f;
    const float VanishY = 505f;
    // Below 1.0 lifts the lights a little above the road surface, like car lights.
    const float RoadY = 0.25f;
    const float RoadHalfWidth = 3.4f;
    // The two head lights of one chain are this far apart, in world units.
    const float PairOffset = 0.25f;
    // Right lane chains start near the camera and go away. Left lane chains
    // start at the far end and come toward the camera.
    const float AwaySpawnZ = 2.2f;

    struct Drop
    {
        public float X;
        public float Y;
        public float Speed;
        public float Len;
    }

    // A colored light streak that flies toward the camera over the road.
    // X and Y are world offsets from the vanishing point, so every chain
    // spawns at the same screen height and spreads only sideways.
    struct ColorStreak
    {
        public float X;
        public float Z;
        public float Speed;
        public float Width;
        public Color Color;
        // Away = right lane tail lights (red, moving away). False = left lane
        // head lights (white-blue, moving toward the camera).
        public bool Away;
    }

    struct Sign
    {
        public Vector2 Pos;
        public Color Color;
        public float SizeX;
        public float SizeY;
        public float Phase;
        public int Meter;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Drop[] drops = new Drop[DropCount];
    readonly Sign[] signs = new Sign[SignCount];
    readonly ColorStreak[] colorStreaks = new ColorStreak[ColorStreakCount];
    readonly float[] bands = new float[4];
    readonly Random random = new(9191);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    // Ground spotlight that wanders over the wet road, like a light from above.
    float spotX = 420f;
    float spotY = 630f;
    float spotTargetX = 900f;
    float spotTargetY = 650f;
    const float SpotSpeed = 170f;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "city_scene.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < DropCount; i++)
        {
            drops[i].X = (float)random.NextDouble() * (ScreenW + 200f) - 100f;
            drops[i].Y = (float)random.NextDouble() * ScreenH;
            drops[i].Speed = 850f + (float)random.NextDouble() * 650f;
            drops[i].Len = 16f + (float)random.NextDouble() * 30f;
        }

        signs[0] = new Sign { Pos = new Vector2(250f, 360f), Color = new Color(255, 60, 220), SizeX = 2.4f, SizeY = 1.4f, Phase = 0.3f, Meter = 0 };
        signs[1] = new Sign { Pos = new Vector2(390f, 500f), Color = new Color(60, 220, 255), SizeX = 1.8f, SizeY = 0.9f, Phase = 1.4f, Meter = 1 };
        signs[2] = new Sign { Pos = new Vector2(900f, 300f), Color = new Color(255, 150, 50), SizeX = 2.2f, SizeY = 1.3f, Phase = 2.2f, Meter = 2 };
        signs[3] = new Sign { Pos = new Vector2(1040f, 470f), Color = new Color(255, 70, 160), SizeX = 2.0f, SizeY = 1.1f, Phase = 3.1f, Meter = 3 };
        signs[4] = new Sign { Pos = new Vector2(700f, 340f), Color = new Color(70, 230, 255), SizeX = 1.1f, SizeY = 0.7f, Phase = 4.0f, Meter = 1 };
        signs[5] = new Sign { Pos = new Vector2(560f, 420f), Color = new Color(120, 110, 255), SizeX = 1.0f, SizeY = 0.6f, Phase = 5.2f, Meter = 0 };

        for (int i = 0; i < ColorStreakCount; i++)
            RespawnStreak(ref colorStreaks[i]);
    }

    void RespawnStreak(ref ColorStreak s)
    {
        // Two lanes of traffic: right lane red tail lights going away, left
        // lane white-blue head lights coming toward the camera.
        bool away = random.Next(2) == 0;
        s.Away = away;
        s.X = (away ? 1f : -1f) * (RoadHalfWidth * 0.15f + (float)random.NextDouble() * RoadHalfWidth * 0.75f);
        s.Z = away ? AwaySpawnZ : FarZ;
        s.Speed = StreakSpeed;
        s.Width = 1.8f + (float)random.NextDouble() * 2.0f;
        s.Color = away ? new Color(255, 40, 35) : new Color(195, 225, 255);
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Four frequency bands from the mixer meters drive the neon signs.
        int n = meters.Length;
        for (int b = 0; b < 4; b++)
        {
            int first = 10 + b * 18;
            int last = Math.Min(first + 18, n);
            int peak = Meters.ValueMin;
            for (int m = first; m < last; m++)
            {
                if (meters[m] > peak)
                    peak = meters[m];
            }
            float v = (peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin);
            bands[b] += (Math.Clamp(v, 0f, 1f) - bands[b]) * MathF.Min(1f, dt * 10f);
        }

        float boost = 1f + 0.35f * loudAmount;
        for (int i = 0; i < DropCount; i++)
        {
            drops[i].Y += drops[i].Speed * boost * dt;
            drops[i].X += drops[i].Speed * 0.12f * dt;
            if (drops[i].Y > ScreenH + 40f)
            {
                drops[i].Y = -40f - (float)random.NextDouble() * 120f;
                drops[i].X = (float)random.NextDouble() * (ScreenW + 300f) - 260f;
            }
        }

        // Ground spotlight wanders to a new spot on the road, then picks another.
        float sx = spotTargetX - spotX;
        float sy = spotTargetY - spotY;
        float sd = MathF.Sqrt(sx * sx + sy * sy);
        if (sd < 8f)
        {
            spotTargetX = 90f + (float)random.NextDouble() * 1100f;
            spotTargetY = 565f + (float)random.NextDouble() * 135f;
        }
        else
        {
            spotX += sx / sd * SpotSpeed * dt;
            spotY += sy / sd * SpotSpeed * dt;
        }

        // Colored streaks fly past toward the camera from the center.
        for (int i = 0; i < ColorStreakCount; i++)
        {
            ColorStreak s = colorStreaks[i];
            if (s.Away)
            {
                s.Z += s.Speed * dt;
                if (s.Z >= 27f)
                    RespawnStreak(ref s);
            }
            else
            {
                s.Z -= s.Speed * dt;
                // Keep each streak in flight until it is 10 units behind the camera.
                if (s.Z <= -10f)
                    RespawnStreak(ref s);
            }
            colorStreaks[i] = s;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(4, 5, 12));
        if (spriteBatch == null || scene == null || glow == null || pixel == null)
            return;

        // City photo.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        spriteBatch.End();

        // Neon sign glow, wet road reflections and fog.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < SignCount; i++)
        {
            Sign s = signs[i];
            float b = bands[s.Meter];
            float flicker = 0.75f + 0.25f * MathF.Sin(elapsedSeconds * (9f + i) + s.Phase);
            float pulse = (0.10f + 0.42f * b) * flicker;
            spriteBatch.Draw(glow, s.Pos, null, s.Color * pulse, 0f, new Vector2(128f, 128f), new Vector2(s.SizeX, s.SizeY), SpriteEffects.None, 0f);
            // Reflection below on the wet road.
            float ry = 540f + (s.Pos.Y - 250f) * 0.55f;
            float rx = s.Pos.X * 0.85f + 640f * 0.15f;
            float reflectA = (0.06f + 0.30f * b * (0.5f + 0.5f * loudAmount)) * flicker;
            spriteBatch.Draw(glow, new Vector2(rx, ry), null, s.Color * reflectA, 0f, new Vector2(128f, 128f), new Vector2(s.SizeX * 0.85f, 2.6f), SpriteEffects.None, 0f);
        }
        // Low fog over the road.
        spriteBatch.Draw(glow, new Vector2(640f, 660f), null, new Color(90, 60, 160) * (0.12f + 0.14f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(13f, 2.2f), SpriteEffects.None, 0f);
        // Ground spotlight: a soft oval pool of light from above, plus a bright core.
        float spotA = 0.40f + 0.22f * loudAmount;
        spriteBatch.Draw(glow, new Vector2(spotX, spotY), null, new Color(255, 236, 190) * spotA, 0f, new Vector2(128f, 128f), new Vector2(3.0f, 1.15f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(spotX - 18f, spotY - 12f), null, new Color(255, 250, 235) * (spotA * 0.9f), 0f, new Vector2(128f, 128f), new Vector2(0.95f, 0.42f), SpriteEffects.None, 0f);

        // Headlight streaks coming toward the camera low over the road. Each
        // streak is a chain of soft see-through blobs: big and bright at the
        // front, smaller and fainter behind. No ribbons.
        Vector2 vanish = new(VanishX, VanishY);
        float streakBoost = 0.60f + 0.35f * loudAmount;
        for (int i = 0; i < ColorStreakCount; i++)
        {
            ColorStreak s = colorStreaks[i];
            // Fade in at the far end only. The chain stays at full strength
            // until it passes the camera or leaves the bottom of the view.
            float fadeFar = Math.Clamp((27.0f - s.Z) / 3.0f, 0f, 1f);
            float a = fadeFar * streakBoost;
            if (a <= 0.01f)
                continue;
            // Draw the tail first, then the head, so the head sits on top.
            for (int k = StreakLinks - 1; k >= 0; k--)
            {
                // Fixed spacing: each blob in the chain sits 0.1 units behind the one in front.
                float zk = s.Z + k * StreakLinkStep;
                if (zk <= 0.35f)
                    continue;
                float r = Focal / zk;
                Vector2 p = vanish + new Vector2(s.X, RoadY) * r;
                // No tail: every blob in the chain has the same transparency,
                // and none fade near the camera or the screen edge.
                float ak = a;
                if (ak <= 0.01f)
                    continue;
                float size = s.Width * 0.16f / zk;
                // Each chain is really two chains side by side, 0.5 units apart,
                // like a left and a right head light.
                Vector2 pL = vanish + new Vector2(s.X - PairOffset, RoadY) * r;
                Vector2 pR = vanish + new Vector2(s.X + PairOffset, RoadY) * r;
                spriteBatch.Draw(glow, pL, null, s.Color * (ak * 0.60f), 0f, new Vector2(128f, 128f), new Vector2(size * 0.85f, size * 0.62f), SpriteEffects.None, 0f);
                spriteBatch.Draw(glow, pR, null, s.Color * (ak * 0.60f), 0f, new Vector2(128f, 128f), new Vector2(size * 0.85f, size * 0.62f), SpriteEffects.None, 0f);
                // Only the oncoming head lights get a white core. Tail lights stay red.
                if (k == 0 && !s.Away)
                {
                    spriteBatch.Draw(glow, pL, null, new Color(255, 250, 240) * (ak * 0.40f), 0f, new Vector2(128f, 128f), new Vector2(size * 0.45f, size * 0.32f), SpriteEffects.None, 0f);
                    spriteBatch.Draw(glow, pR, null, new Color(255, 250, 240) * (ak * 0.40f), 0f, new Vector2(128f, 128f), new Vector2(size * 0.45f, size * 0.32f), SpriteEffects.None, 0f);
                }
            }
        }
        spriteBatch.End();

        // Rain streaks.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float rainA = 0.10f + 0.22f * loudAmount;
        for (int i = 0; i < DropCount; i++)
        {
            Vector2 p0 = new(drops[i].X, drops[i].Y);
            Vector2 p1 = new(drops[i].X - drops[i].Len * 0.12f, drops[i].Y - drops[i].Len);
            SceneUtil.DrawLine(spriteBatch, pixel, p1, p0, new Color(170, 220, 255) * rainA, 1.4f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        scene?.Dispose();
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
