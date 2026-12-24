using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key K: lone samurai before a torii gate under a full moon. Petals drift in
// the wind, fireflies glow, the moon burns brighter with loudness and a sword
// slash flashes across the screen on loud hits.
sealed class SamuraiVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int PetalCount = 80;
    const int FlyCount = 34;
    const float MoonX = 637f;
    const float MoonY = 290f;

    struct Petal
    {
        public Vector2 Pos;
        public float Speed;
        public float Phase;
        public float Size;
        public float Rot;
        public float RotSpeed;
    }

    struct Fly
    {
        public Vector2 Pos;
        public float Phase;
        public float Speed;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Petal[] petals = new Petal[PetalCount];
    readonly Fly[] flies = new Fly[FlyCount];
    readonly Random random = new(5353);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    float slashAge = -1f;
    float slashDir;
    float slashY;
    bool loud;
    bool wasLoud;
    float loudAmount;
    float moonPulse;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "samurai_scene.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < PetalCount; i++)
        {
            petals[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, (float)random.NextDouble() * ScreenH);
            petals[i].Speed = 34f + (float)random.NextDouble() * 60f;
            petals[i].Phase = (float)random.NextDouble() * MathF.Tau;
            petals[i].Size = 5f + (float)random.NextDouble() * 9f;
            petals[i].Rot = (float)random.NextDouble() * MathF.Tau;
            petals[i].RotSpeed = ((float)random.NextDouble() * 2f - 1f) * 2.4f;
        }
        for (int i = 0; i < FlyCount; i++)
        {
            flies[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 380f + (float)random.NextDouble() * 320f);
            flies[i].Phase = (float)random.NextDouble() * MathF.Tau;
            flies[i].Speed = 12f + (float)random.NextDouble() * 26f;
            flies[i].Size = 0.06f + (float)random.NextDouble() * 0.10f;
        }
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        moonPulse += (loudAmount - moonPulse) * MathF.Min(1f, dt * 6f);

        // A sword slash flickers across the scene on each new loud hit.
        if (loud && !wasLoud && slashAge < 0f)
        {
            slashAge = 0f;
            slashDir = random.Next(2) == 0 ? 1f : -1f;
            slashY = 360f + (float)random.NextDouble() * 220f;
        }
        if (slashAge >= 0f)
        {
            slashAge += dt;
            if (slashAge > 0.35f)
                slashAge = -1f;
        }

        float wind = 1f + 0.3f * MathF.Sin(elapsedSeconds * 0.4f);
        for (int i = 0; i < PetalCount; i++)
        {
            Petal p = petals[i];
            p.Pos.X += (-(26f + p.Speed * 0.55f) * wind + MathF.Sin(elapsedSeconds * 1.1f + p.Phase) * 38f) * dt;
            p.Pos.Y += (p.Speed * 0.85f + MathF.Cos(elapsedSeconds * 0.9f + p.Phase) * 20f) * dt;
            p.Rot += p.RotSpeed * dt;
            if (p.Pos.Y > ScreenH + 24f)
            {
                p.Pos.Y = -24f;
                p.Pos.X = (float)random.NextDouble() * (ScreenW + 100f);
            }
            if (p.Pos.X < -40f)
            {
                p.Pos.X = ScreenW + 30f;
                p.Pos.Y = (float)random.NextDouble() * ScreenH * 0.7f;
            }
            petals[i] = p;
        }

        for (int i = 0; i < FlyCount; i++)
        {
            Fly f = flies[i];
            f.Pos.X += MathF.Sin(elapsedSeconds * 0.7f + f.Phase) * f.Speed * dt;
            f.Pos.Y += MathF.Cos(elapsedSeconds * 0.9f + f.Phase * 1.7f) * f.Speed * 0.6f * dt;
            if (f.Pos.X < 20f || f.Pos.X > ScreenW - 20f || f.Pos.Y < 320f || f.Pos.Y > ScreenH - 20f)
            {
                f.Pos = new Vector2(40f + (float)random.NextDouble() * (ScreenW - 80f), 400f + (float)random.NextDouble() * 280f);
            }
            flies[i] = f;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(5, 5, 14));
        if (spriteBatch == null || scene == null || glow == null || disc == null || pixel == null)
            return;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        // Petals.
        for (int i = 0; i < PetalCount; i++)
        {
            Petal p = petals[i];
            Color c = new Color(255, 165, 200) * 0.85f;
            spriteBatch.Draw(disc, p.Pos, null, c, p.Rot, new Vector2(128f, 128f), new Vector2(p.Size / 128f, p.Size * 0.55f / 128f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Moon halo, fireflies, torii glow and the slash.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(MoonX, MoonY), null, new Color(255, 235, 190) * (0.22f + 0.30f * moonPulse), 0f, new Vector2(128f, 128f), new Vector2(3.8f + 0.6f * moonPulse, 3.8f + 0.6f * moonPulse), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(MoonX, MoonY), null, new Color(255, 250, 225) * (0.10f + 0.22f * moonPulse), 0f, new Vector2(128f, 128f), 2.2f, SpriteEffects.None, 0f);
        // Red torii gate glow on loud parts.
        spriteBatch.Draw(glow, new Vector2(230f, 300f), null, new Color(255, 50, 40) * (0.08f + 0.20f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(1.4f, 2.2f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(1050f, 300f), null, new Color(255, 50, 40) * (0.08f + 0.20f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(1.4f, 2.2f), SpriteEffects.None, 0f);
        // Low mist.
        spriteBatch.Draw(glow, new Vector2(640f, 700f), null, new Color(140, 110, 180) * (0.12f + 0.12f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(13f, 1.8f), SpriteEffects.None, 0f);

        for (int i = 0; i < FlyCount; i++)
        {
            Fly f = flies[i];
            float tw = 0.5f + 0.5f * MathF.Sin(elapsedSeconds * 2.6f + f.Phase);
            float a = (0.25f + 0.55f * tw) * (0.6f + 0.6f * loudAmount);
            spriteBatch.Draw(glow, f.Pos, null, new Color(255, 215, 140) * a, 0f, new Vector2(128f, 128f), f.Size * (0.8f + 0.5f * tw), SpriteEffects.None, 0f);
        }

        // Slash line across the scene.
        if (slashAge >= 0f)
        {
            float u = slashAge / 0.35f;
            float a = MathF.Sin(u * MathF.PI);
            float cx = 640f;
            float cy = slashY;
            float len = 520f;
            Vector2 p0 = new(cx - len * slashDir, cy - len * 0.45f);
            Vector2 p1 = new(cx + len * slashDir, cy + len * 0.45f);
            SceneUtil.DrawLine(spriteBatch, pixel, p0, p1, new Color(210, 240, 255) * (0.95f * a), 6f);
            SceneUtil.DrawLine(spriteBatch, pixel, p0, p1, new Color(255, 255, 255) * a, 2.2f);
            spriteBatch.Draw(glow, new Vector2(cx, cy), null, new Color(160, 220, 255) * (0.55f * a), 0.42f * slashDir, new Vector2(128f, 128f), new Vector2(4.5f, 0.5f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        scene?.Dispose();
        glow?.Dispose();
        disc?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
