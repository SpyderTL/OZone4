using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key 6: deep sea. Shark and whale silhouettes swim by the camera.
// A wave of blue light and the glowing jellyfish follow loudness.
sealed class DeepSeaVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int JellyCount = 7;
    const int PlanktonCount = 140;
    const int BubbleCount = 26;
    const int SchoolCount = 3;
    const int FishPerSchool = 11;
    const int FishCount = SchoolCount * FishPerSchool;

    sealed class Jelly
    {
        public Vector2 Pos;
        public float BaseY;
        public float Phase;
        public float Size;
        public float Drift;
    }

    sealed class Swimmer
    {
        public bool Whale;
        public Vector2 Pos;
        public float Speed;
        public float Scale;
        public float BaseY;
        public float Phase;
        public bool Waiting;
        public float WaitTimer;
    }

    struct Dot
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    struct Fish
    {
        public Vector2 Pos;
        public Vector2 Vel;
        public Vector2 Offset;
        public float Speed;
        public float Phase;
        public int School;
    }

    static readonly Vector2[] SchoolBase =
    {
        new Vector2(340f, 210f),
        new Vector2(880f, 250f),
        new Vector2(620f, 470f),
    };

    sealed class Bubble
    {
        public bool Active;
        public Vector2 Pos;
        public float Speed;
        public float Phase;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Jelly[] jellies = new Jelly[JellyCount];
    readonly Dot[] plankton = new Dot[PlanktonCount];
    readonly Bubble[] bubbles = new Bubble[BubbleCount];
    readonly Fish[] fish = new Fish[FishCount];
    readonly Random random = new(6161);
    readonly List<Swimmer> swimmers = new();
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? scene;
    Texture2D? shark;
    Texture2D? whale;
    Texture2D? pixel;
    float elapsedSeconds;
    float bubbleTimer;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        scene = SceneUtil.Load(graphicsDevice, "sea_scene.png");
        shark = SceneUtil.Load(graphicsDevice, "shark.png");
        whale = SceneUtil.Load(graphicsDevice, "whale.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        // One shark and one whale.
        swimmers.Add(new Swimmer { Whale = false, Pos = new Vector2(1380f, 300f), Speed = -40f, Scale = 0.85f, BaseY = 300f, Phase = 0.4f });
        swimmers.Add(new Swimmer { Whale = true, Pos = new Vector2(1960f, 250f), Speed = -18f, Scale = 1.00f, BaseY = 250f, Phase = 1.7f });

        for (int i = 0; i < JellyCount; i++)
        {
            jellies[i] = new Jelly
            {
                Pos = new Vector2(100f + i * 165f + (float)random.NextDouble() * 50f, 0f),
                BaseY = 150f + (float)random.NextDouble() * 240f,
                Phase = (float)random.NextDouble() * MathF.Tau,
                Size = 26f + (float)random.NextDouble() * 26f,
                Drift = (random.Next(2) == 0 ? -1f : 1f) * (6f + (float)random.NextDouble() * 12f),
            };
            jellies[i].Pos = new Vector2(jellies[i].Pos.X, jellies[i].BaseY);
        }
        for (int i = 0; i < PlanktonCount; i++)
        {
            plankton[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 60f + (float)random.NextDouble() * 580f);
            plankton[i].Phase = (float)random.NextDouble() * MathF.Tau;
            plankton[i].Size = 1.5f + (float)random.NextDouble() * 2.5f;
        }
        for (int i = 0; i < BubbleCount; i++)
            bubbles[i] = new Bubble();

        for (int s = 0; s < SchoolCount; s++)
        {
            for (int k = 0; k < FishPerSchool; k++)
            {
                int idx = s * FishPerSchool + k;
                float ang = (float)random.NextDouble() * MathF.Tau;
                float rad = MathF.Sqrt((float)random.NextDouble());
                fish[idx].Offset = new Vector2(MathF.Cos(ang) * rad * 62f, MathF.Sin(ang) * rad * 26f);
                fish[idx].School = s;
                fish[idx].Phase = (float)random.NextDouble() * MathF.Tau;
                fish[idx].Speed = 0.8f + (float)random.NextDouble() * 0.45f;
                fish[idx].Pos = SchoolBase[s] + fish[idx].Offset;
                fish[idx].Vel = Vector2.Zero;
            }
        }
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        float boost = 1f + 0.45f * loudAmount;
        for (int i = 0; i < swimmers.Count; i++)
        {
            Swimmer s = swimmers[i];
            s.Pos.Y = s.BaseY + MathF.Sin(elapsedSeconds * 0.6f + s.Phase) * 14f;
            if (s.Waiting)
            {
                // Stay off screen for a while, then swim back the other way.
                s.WaitTimer -= dt;
                if (s.WaitTimer <= 0f)
                {
                    s.Waiting = false;
                    s.Speed = -s.Speed;
                    s.BaseY = 230f + (float)random.NextDouble() * 260f;
                }
                continue;
            }
            s.Pos.X += s.Speed * boost * dt;
            float margin = (s.Whale ? 460f : 280f) * s.Scale + 80f;
            if ((s.Speed < 0f && s.Pos.X < -margin) || (s.Speed > 0f && s.Pos.X > ScreenW + margin))
            {
                s.Waiting = true;
                s.WaitTimer = 8f + (float)random.NextDouble() * 4f;
            }
        }

        for (int i = 0; i < JellyCount; i++)
        {
            Jelly j = jellies[i];
            j.Pos.X += MathF.Sin(elapsedSeconds * 0.25f + j.Phase) * j.Drift * dt;
            j.Pos.Y = j.BaseY + MathF.Sin(elapsedSeconds * 0.45f + j.Phase) * 16f;
        }

        bubbleTimer -= dt;
        if (bubbleTimer <= 0f)
        {
            bubbleTimer = 0.12f + (float)random.NextDouble() * 0.4f;
            SpawnBubble();
        }
        for (int i = 0; i < BubbleCount; i++)
        {
            Bubble b = bubbles[i];
            if (!b.Active)
                continue;
            b.Pos.Y -= b.Speed * dt;
            b.Pos.X += MathF.Sin(elapsedSeconds * 2.2f + b.Phase) * 12f * dt;
            if (b.Pos.Y < 100f)
                b.Active = false;
        }

        // Fish schools: drift in a tight group when quiet, dart away when loud.
        for (int s = 0; s < SchoolCount; s++)
        {
            Vector2 center = SchoolBase[s] + new Vector2(
                MathF.Sin(elapsedSeconds * 0.13f + s * 1.9f) * 60f,
                MathF.Sin(elapsedSeconds * 0.21f + s * 2.7f) * 26f);
            float formAngle = elapsedSeconds * 0.18f + s * 1.3f;
            float ca = MathF.Cos(formAngle);
            float sa = MathF.Sin(formAngle);
            for (int k = 0; k < FishPerSchool; k++)
            {
                int idx = s * FishPerSchool + k;
                Fish f = fish[idx];
                float wx = f.Offset.X + MathF.Sin(elapsedSeconds * 0.9f + f.Phase) * 7f;
                float wy = f.Offset.Y + MathF.Cos(elapsedSeconds * 1.1f + f.Phase) * 5f;
                Vector2 target = center + new Vector2(wx * ca - wy * sa, wx * sa + wy * ca);
                if (loudAmount > 0.12f)
                {
                    Vector2 away = f.Pos - center;
                    if (away.LengthSquared() < 100f)
                        away = f.Offset.LengthSquared() > 1f ? f.Offset : new Vector2(MathF.Cos(f.Phase), MathF.Sin(f.Phase));
                    away = Vector2.Normalize(away);
                    Vector2 perp = new(-away.Y, away.X);
                    // Steer back inward near the screen edges so the fish stay in view.
                    Vector2 push = Vector2.Zero;
                    if (f.Pos.X < 90f)
                        push.X += (90f - f.Pos.X) / 90f;
                    if (f.Pos.X > ScreenW - 90f)
                        push.X -= (f.Pos.X - (ScreenW - 90f)) / 90f;
                    if (f.Pos.Y < 110f)
                        push.Y += (110f - f.Pos.Y) / 110f;
                    if (f.Pos.Y > ScreenH - 130f)
                        push.Y -= (f.Pos.Y - (ScreenH - 130f)) / 130f;
                    Vector2 roam = away + push * 2.2f + perp * 0.45f * MathF.Sin(elapsedSeconds * 4f + f.Phase);
                    if (roam.LengthSquared() > 0.001f)
                        roam = Vector2.Normalize(roam);
                    Vector2 dart = roam * (200f + 90f * f.Speed);
                    f.Vel = Vector2.Lerp(f.Vel, dart, Math.Clamp(dt * 6f, 0f, 1f));
                }
                else
                {
                    Vector2 toTarget = target - f.Pos;
                    Vector2 desired = toTarget.LengthSquared() > 16f ? Vector2.Normalize(toTarget) * MathF.Min(24f, toTarget.Length() * 1.3f) : Vector2.Zero;
                    f.Vel = Vector2.Lerp(f.Vel, desired, Math.Clamp(dt * 1.5f, 0f, 1f));
                }
                // Keep the fish on screen.
                Vector2 next = f.Pos + f.Vel * dt;
                next.X = Math.Clamp(next.X, 26f, ScreenW - 26f);
                next.Y = Math.Clamp(next.Y, 64f, 624f);
                f.Pos = next;
                fish[idx] = f;
            }
        }
    }

    void SpawnBubble()
    {
        Bubble? b = null;
        for (int i = 0; i < BubbleCount; i++)
        {
            if (!bubbles[i].Active)
            {
                b = bubbles[i];
                break;
            }
        }
        if (b == null)
            return;
        b.Active = true;
        b.Pos = new Vector2((float)random.NextDouble() * ScreenW, 680f);
        b.Speed = 26f + (float)random.NextDouble() * 46f;
        b.Phase = (float)random.NextDouble() * MathF.Tau;
        b.Size = 3f + (float)random.NextDouble() * 5f;
    }

    // Slow wave of light that runs from left to right.
    float WaveAt(float x)
    {
        return 0.5f + 0.5f * MathF.Sin(elapsedSeconds * 1.7f - x * 0.008f);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(3, 10, 22));
        if (spriteBatch == null || pixel == null || disc == null)
            return;

        // Water wash, plankton and glowing jellyfish.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, ScreenH),
            new Color(18, 70, 130) * (loudAmount * (0.16f + 0.08f * MathF.Sin(elapsedSeconds * 1.7f))));
        for (int i = 0; i < PlanktonCount; i++)
        {
            float wave = WaveAt(plankton[i].Pos.X);
            float a = 0.12f + 0.20f * (0.5f + 0.5f * MathF.Sin(elapsedSeconds * 1.2f + plankton[i].Phase)) + 0.30f * loudAmount * wave;
            spriteBatch.Draw(glow, plankton[i].Pos, null, new Color(120, 200, 240) * a, 0f,
                new Vector2(128f, 128f), plankton[i].Size / 128f, SpriteEffects.None, 0f);
        }
        for (int i = 0; i < JellyCount; i++)
        {
            Jelly j = jellies[i];
            float wave = WaveAt(j.Pos.X);
            float bright = 0.22f + 0.62f * loudAmount * (0.35f + 0.65f * wave);
            spriteBatch.Draw(glow, j.Pos, null, new Color(90, 200, 255) * bright, 0f,
                new Vector2(128f, 128f), new Vector2(j.Size * 1.5f / 128f, j.Size / 128f), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, j.Pos, null, new Color(190, 240, 255) * (bright * 0.5f), 0f,
                new Vector2(128f, 128f), j.Size * 0.75f / 128f, SpriteEffects.None, 0f);
            // Tentacles.
            for (int k = 0; k < 5; k++)
            {
                float startX = j.Pos.X + (k - 2f) * j.Size * 0.18f;
                float startY = j.Pos.Y + j.Size * 0.3f;
                Vector2 prev = new(startX, startY);
                float len = j.Size * 2.4f;
                for (int s = 1; s <= 4; s++)
                {
                    float st = s / 4f;
                    float sx = startX + MathF.Sin(elapsedSeconds * 1.4f + s * 0.9f + j.Phase + k) * 7f * st;
                    float sy = startY + len * st;
                    SceneUtil.DrawLine(spriteBatch, pixel, prev, new Vector2(sx, sy), new Color(70, 160, 240) * (bright * 0.55f), 2.2f);
                    prev = new Vector2(sx, sy);
                }
            }
        }
        spriteBatch.End();

        // Kelp and seabed silhouette.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, Vector2.Zero, Color.White);

        // Shark and whale silhouettes passing the camera.
        for (int i = 0; i < swimmers.Count; i++)
        {
            Swimmer s = swimmers[i];
            Texture2D? tex = s.Whale ? whale : shark;
            if (tex == null)
                continue;
            SpriteEffects fx = s.Speed < 0f ? SpriteEffects.None : SpriteEffects.FlipHorizontally;
            float rot = MathF.Sin(elapsedSeconds * 1.3f + s.Phase) * 0.035f * (s.Speed < 0f ? 1f : -1f);
            spriteBatch.Draw(tex, s.Pos, null, Color.White, rot, new Vector2(tex.Width * 0.5f, tex.Height * 0.5f), s.Scale, fx, 0f);
        }
        spriteBatch.End();

        // Fish silhouettes.
        Color fishColor = new(4, 9, 17);
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        for (int i = 0; i < FishCount; i++)
        {
            Fish f = fish[i];
            Vector2 dir = f.Vel.LengthSquared() > 1f ? Vector2.Normalize(f.Vel) : new Vector2(-1f, 0f);
            Vector2 perp = new(-dir.Y, dir.X);
            float angle = MathF.Atan2(dir.Y, dir.X);
            float len = 9f + 2f * f.Speed;
            spriteBatch.Draw(disc, f.Pos, null, fishColor, angle, new Vector2(128f, 128f), new Vector2(len / 128f, 4f / 128f), SpriteEffects.None, 0f);
            Vector2 tailBase = f.Pos - dir * len;
            Vector2 tailTip = f.Pos - dir * (len * 1.75f);
            SceneUtil.DrawLine(spriteBatch, pixel, tailBase, tailTip + perp * 5f, fishColor, 2.4f);
            SceneUtil.DrawLine(spriteBatch, pixel, tailBase, tailTip - perp * 5f, fishColor, 2.4f);
            SceneUtil.DrawLine(spriteBatch, pixel, tailBase, tailTip, fishColor, 2.4f);
        }
        spriteBatch.End();

        // Bubbles.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < BubbleCount; i++)
        {
            Bubble b = bubbles[i];
            if (!b.Active)
                continue;
            float a = 0.45f * MathF.Min(1f, (b.Pos.Y - 100f) / 80f);
            spriteBatch.Draw(glow, b.Pos, null, new Color(140, 210, 240) * a, 0f,
                new Vector2(128f, 128f), b.Size * 2f / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        scene?.Dispose();
        shark?.Dispose();
        whale?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
