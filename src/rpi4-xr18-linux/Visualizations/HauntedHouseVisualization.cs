using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using System.Globalization;

namespace Rpi4Xr18Linux.Visualizations;

// Key 5: haunted house on a hill. Windows light up one by one and bats pour out when loud.
sealed class HauntedHouseVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int BatCount = 10;
    const int StarCount = 110;

    struct Window
    {
        public Vector2 Center;
        public Vector2 Size;
        public float Lit;
    }

    sealed class Bat
    {
        public Vector2 Roost;
        public Vector2 LastPosition;
        public float Delay;
        public float OrbitAngle;
        public float OrbitSpeed;
        public float RadiusX;
        public float RadiusY;
        public float Phase;
        public float Mix;
        public float FlapClock;
        public float Scale;
        public bool FaceLeft;
    }

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Window[] windows = new Window[8];
    int windowCount;
    readonly Bat[] bats = new Bat[BatCount];
    readonly Star[] stars = new Star[StarCount];
    readonly Random random = new(5151);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? scene;
    readonly Texture2D[] batFly = new Texture2D[2];
    Texture2D? pixel;
    float elapsedSeconds;
    float stateChangedAt;
    float nextFace = 40f;
    float faceAge = -1f;
    int faceWindow;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        scene = SceneUtil.Load(graphicsDevice, "haunted_scene.png");
        batFly[0] = SceneUtil.Load(graphicsDevice, "bat_fly_0.png");
        batFly[1] = SceneUtil.Load(graphicsDevice, "bat_fly_1.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        string path = Path.Combine(AppContext.BaseDirectory, "Assets", "haunted_windows.txt");
        windowCount = 0;
        foreach (string line in File.ReadAllLines(path))
        {
            string[] parts = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length < 4 || windowCount >= windows.Length)
                continue;
            if (float.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out float cx) &&
                float.TryParse(parts[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float cy) &&
                float.TryParse(parts[2], NumberStyles.Float, CultureInfo.InvariantCulture, out float w) &&
                float.TryParse(parts[3], NumberStyles.Float, CultureInfo.InvariantCulture, out float h))
            {
                windows[windowCount].Center = new Vector2(cx, cy);
                windows[windowCount].Size = new Vector2(w, h);
                windowCount++;
            }
        }

        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, (float)random.NextDouble() * 400f + 8f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 2.5f + (float)random.NextDouble() * 4f;
        }
        for (int i = 0; i < BatCount; i++)
        {
            float t = (i + (float)random.NextDouble()) / BatCount;
            bool left = i % 2 == 0;
            Vector2 roost = left
                ? new Vector2(MathHelper.Lerp(455f, 630f, t), MathHelper.Lerp(392f, 280f, t))
                : new Vector2(MathHelper.Lerp(650f, 825f, t), MathHelper.Lerp(280f, 392f, t));
            Bat b = new()
            {
                Roost = roost,
                Delay = i * 0.13f + (float)random.NextDouble() * 0.35f,
                OrbitAngle = (float)random.NextDouble() * MathF.Tau,
                OrbitSpeed = (random.Next(2) == 0 ? -1f : 1f) * (0.5f + (float)random.NextDouble() * 0.6f),
                RadiusX = 230f + (float)random.NextDouble() * 200f,
                RadiusY = 120f + (float)random.NextDouble() * 110f,
                Phase = (float)random.NextDouble() * MathF.Tau,
                FlapClock = (float)random.NextDouble() * 2f,
                Scale = 0.5f + (float)random.NextDouble() * 0.3f,
            };
            b.LastPosition = roost;
            bats[i] = b;
        }
        nextFace = 40f + (float)random.NextDouble() * 25f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        bool wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        if (loud != wasLoud)
            stateChangedAt = elapsedSeconds;

        // Windows light up one by one while the music is loud.
        for (int i = 0; i < windowCount; i++)
        {
            float target = loud && elapsedSeconds - stateChangedAt >= i * 0.18f ? 1f : 0f;
            Window w = windows[i];
            if (w.Lit < target)
                w.Lit = MathF.Min(target, w.Lit + dt * 2.2f);
            else
                w.Lit = MathF.Max(target, w.Lit - dt * 1.6f);
            windows[i] = w;
        }

        // Bats leave the roof when loud and return when quiet.
        for (int i = 0; i < BatCount; i++)
        {
            Bat b = bats[i];
            float desired = loud ? 1f : 0f;
            if (elapsedSeconds - stateChangedAt >= b.Delay)
            {
                if (b.Mix < desired)
                    b.Mix = MathF.Min(desired, b.Mix + dt / 1.1f);
                else if (b.Mix > desired)
                    b.Mix = MathF.Max(desired, b.Mix - dt / 1.4f);
            }
            if (b.Mix > 0.02f)
                b.FlapClock += dt * 14f;
        }

        // Rare face in a lit window.
        if (loud && elapsedSeconds >= nextFace)
        {
            faceAge = 0f;
            faceWindow = random.Next(Math.Max(1, windowCount));
            nextFace = elapsedSeconds + 45f + (float)random.NextDouble() * 25f;
        }
        if (faceAge >= 0f)
        {
            faceAge += dt;
            if (faceAge > 2.6f)
                faceAge = -1f;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(7, 9, 20));
        if (spriteBatch == null)
            return;

        // Mist, stars and moon glow.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 640f), null, new Color(60, 70, 120) * 0.35f, 0f,
            new Vector2(128f, 128f), new Vector2(13f, 5f), SpriteEffects.None, 0f);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.6f + stars[i].Phase * 0.12f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(210, 220, 255) * (0.22f + 0.5f * tw), 0f,
                new Vector2(128f, 128f), stars[i].Size / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.Draw(glow, new Vector2(210f, 120f), null, new Color(170, 190, 230) * 0.35f, 0f,
            new Vector2(128f, 128f), 2.2f, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Moon and house silhouette.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(disc, new Vector2(210f, 120f), null, new Color(225, 228, 215), 0f,
            new Vector2(128f, 128f), 0.36f, SpriteEffects.None, 0f);
        spriteBatch.Draw(scene, Vector2.Zero, Color.White);
        spriteBatch.End();

        // Bats.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        for (int i = 0; i < BatCount; i++)
        {
            Bat b = bats[i];
            float a = b.OrbitAngle + elapsedSeconds * b.OrbitSpeed;
            Vector2 orbit = new(
                640f + MathF.Cos(a) * b.RadiusX + MathF.Sin(elapsedSeconds * 2.7f + b.Phase) * 14f,
                330f + MathF.Sin(a) * b.RadiusY + MathF.Cos(elapsedSeconds * 3.1f + b.Phase) * 12f);
            float m = b.Mix * b.Mix * (3f - 2f * b.Mix);
            Vector2 pos = Vector2.Lerp(b.Roost, orbit, m);
            pos.Y -= MathF.Sin(m * MathF.PI) * 40f;

            float dx = pos.X - b.LastPosition.X;
            if (MathF.Abs(dx) > 0.05f)
                b.FaceLeft = dx < 0f;
            b.LastPosition = pos;

            int frame = ((int)b.FlapClock) & 1;
            spriteBatch.Draw(batFly[frame], pos, null, Color.White, 0f, new Vector2(32f, 32f), b.Scale,
                b.FaceLeft ? SpriteEffects.FlipHorizontally : SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Lit windows.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < windowCount; i++)
        {
            Window w = windows[i];
            if (w.Lit <= 0.01f)
                continue;
            float flick = 0.86f + 0.14f * MathF.Sin(elapsedSeconds * 9f + i * 2.1f);
            float lit = w.Lit * flick;
            spriteBatch.Draw(glow, w.Center, null, new Color(255, 140, 50) * (0.4f * lit), 0f,
                new Vector2(128f, 128f), new Vector2(w.Size.X * 2.4f / 128f, w.Size.Y * 2.2f / 128f), SpriteEffects.None, 0f);
            float gap = 3f;
            float pw = (w.Size.X - gap) * 0.5f;
            float ph = (w.Size.Y - gap) * 0.5f;
            Color pane = new Color(255, 190, 85) * lit;
            for (int py = 0; py < 2; py++)
            {
                for (int px = 0; px < 2; px++)
                {
                    Vector2 panePos = new(w.Center.X - w.Size.X * 0.5f + px * (pw + gap), w.Center.Y - w.Size.Y * 0.5f + py * (ph + gap));
                    spriteBatch.Draw(pixel, panePos, null, pane, 0f, Vector2.Zero, new Vector2(pw, ph), SpriteEffects.None, 0f);
                }
            }
        }
        spriteBatch.End();

        // Rare face silhouette in one window.
        if (faceAge >= 0f && faceWindow < windowCount)
        {
            float a = MathF.Min(1f, faceAge / 0.25f) * MathF.Min(1f, (2.6f - faceAge) / 0.4f);
            Window w = windows[faceWindow];
            float radius = MathF.Min(w.Size.X, w.Size.Y) * 0.36f;
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
            spriteBatch.Draw(disc, w.Center, null, new Color(10, 10, 18) * a, 0f, new Vector2(128f, 128f), radius / 120f, SpriteEffects.None, 0f);
            spriteBatch.End();
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
            float eyeOff = radius * 0.34f;
            float eyeY = w.Center.Y - radius * 0.08f;
            spriteBatch.Draw(glow, new Vector2(w.Center.X - eyeOff, eyeY), null, new Color(255, 210, 90) * a, 0f,
                new Vector2(128f, 128f), 0.09f, SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, new Vector2(w.Center.X + eyeOff, eyeY), null, new Color(255, 210, 90) * a, 0f,
                new Vector2(128f, 128f), 0.09f, SpriteEffects.None, 0f);
            spriteBatch.End();
        }
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        scene?.Dispose();
        batFly[0]?.Dispose();
        batFly[1]?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
