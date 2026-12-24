using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key P: a ghoul rises out of a foggy graveyard. The ghoul is a separate
// image layer over the graveyard background. It sways and climbs with
// loudness, green fog rolls around it and lightning flashes on loud hits.
sealed class GhoulVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int WispCount = 90;
    const float GhoulScale = 0.62f;
    const float GlowScale = 0.75f;
    const int LoudBands = 4;

    struct Wisp
    {
        public Vector2 Pos;
        public float Phase;
        public float Speed;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Wisp[] wisps = new Wisp[WispCount];
    readonly Random random = new(1313);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? ghoul;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;
    float pulse;
    float lightning;
    float nextLightningAt;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "ghoul_graveyard.jpg");
        ghoul = SceneUtil.Load(graphicsDevice, "ghoul_body.png");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < WispCount; i++)
        {
            wisps[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 430f + (float)random.NextDouble() * 290f);
            wisps[i].Phase = (float)random.NextDouble() * MathF.Tau;
            wisps[i].Speed = 3f + (float)random.NextDouble() * 6f;
            wisps[i].Size = 0.04f + (float)random.NextDouble() * 0.08f;
        }
        nextLightningAt = 4f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        bool wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        pulse += (loudAmount - pulse) * MathF.Min(1f, dt * 3f);

        // Lightning on loud hits, plus rare strikes in quiet parts.
        if (loud && !wasLoud)
            lightning = 1f;
        if (elapsedSeconds >= nextLightningAt && !loud)
        {
            lightning = 1f;
            nextLightningAt = elapsedSeconds + 6f + (float)random.NextDouble() * 8f;
        }
        // Flicker the bolt two or three times.
        if (lightning > 0f)
        {
            lightning -= dt * 2.6f;
            if (lightning < 0f)
                lightning = 0f;
        }

        for (int i = 0; i < WispCount; i++)
        {
            Wisp w = wisps[i];
            w.Pos.X += MathF.Sin(elapsedSeconds * 0.25f + w.Phase) * w.Speed * dt;
            w.Pos.Y -= (1f + 2f * pulse) * dt;
            if (w.Pos.Y < 400f)
                w.Pos = new Vector2((float)random.NextDouble() * ScreenW, 720f + (float)random.NextDouble() * 30f);
            if (w.Pos.X < -20f)
                w.Pos.X = ScreenW + 20f;
            if (w.Pos.X > ScreenW + 20f)
                w.Pos.X = -20f;
            wisps[i] = w;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(4, 9, 6));
        if (spriteBatch == null || scene == null || ghoul == null || glow == null || pixel == null)
            return;

        float sway = MathF.Sin(elapsedSeconds * 0.35f) * 0.020f + MathF.Sin(elapsedSeconds * 0.8f) * 0.006f * (0.4f + pulse);
        float ghoulScale = GhoulScale;
        // Ghoul stays at a fixed height; loudness changes only the glow.
        float baseY = 760f;
        float cx = 640f;
        Vector2 origin = new(ghoul.Width * 0.5f, ghoul.Height);
        float drawnH = ghoul.Height * ghoulScale;
        float drawnW = ghoul.Width * ghoulScale;
        float topY = baseY - drawnH;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        // Layer 1: graveyard background.
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        // Lightning flash across the sky.
        if (lightning > 0f)
        {
            float flick = lightning * (0.6f + 0.4f * MathF.Sin(elapsedSeconds * 30f));
            byte la = (byte)(Math.Clamp(flick * 0.30f, 0f, 1f) * 255f);
            spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, ScreenH), new Color((byte)205, (byte)235, (byte)255, la));
        }
        // Solid black bars; the ghoul, glow and wisps draw over them.
        spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, 44), Color.Black);
        spriteBatch.Draw(pixel, new Rectangle(0, ScreenH - 44, ScreenW, 44), Color.Black);
        // Layer 2: ghoul body layer.
        spriteBatch.Draw(ghoul, new Vector2(cx, baseY), null, Color.White, sway, origin, ghoulScale, SpriteEffects.None, 0f);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        // Green fog bank over the ground hides the grave cut.
        spriteBatch.Draw(glow, new Vector2(640f, 705f), null, new Color(90, 220, 120) * ((0.16f + 0.10f * pulse) * GlowScale), 0f, new Vector2(128f, 128f), new Vector2(13f, 2.4f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(360f, 640f), null, new Color(120, 200, 140) * ((0.08f + 0.10f * pulse) * GlowScale), 0f, new Vector2(128f, 128f), new Vector2(6f, 2.0f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(940f, 660f), null, new Color(120, 200, 140) * ((0.08f + 0.10f * pulse) * GlowScale), 0f, new Vector2(128f, 128f), new Vector2(6f, 2.0f), SpriteEffects.None, 0f);
        // Moon glow through cloud.
        float moonFlick = 0.92f + 0.08f * MathF.Sin(elapsedSeconds * 0.45f);
        spriteBatch.Draw(glow, new Vector2(640f, 130f), null, new Color(210, 235, 190) * ((0.10f + 0.12f * pulse + 0.35f * lightning) * GlowScale), 0f, new Vector2(128f, 128f), new Vector2(4.2f, 3.0f) * moonFlick, SpriteEffects.None, 0f);

        // Eye glow follows the rotated head.
        Vector2 eyeL = SceneUtil.RotateAround(new Vector2(cx - drawnW * 0.045f, topY + drawnH * 0.075f), new Vector2(cx, baseY), sway);
        Vector2 eyeR = SceneUtil.RotateAround(new Vector2(cx + drawnW * 0.045f, topY + drawnH * 0.075f), new Vector2(cx, baseY), sway);
        float eyeA = (0.45f + 0.45f * pulse + 0.1f * MathF.Sin(elapsedSeconds * 1.5f)) * GlowScale;
        spriteBatch.Draw(glow, eyeL, null, new Color(110, 255, 130) * eyeA, 0f, new Vector2(128f, 128f), 0.40f + 0.2f * pulse, SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, eyeR, null, new Color(110, 255, 130) * eyeA, 0f, new Vector2(128f, 128f), 0.40f + 0.2f * pulse, SpriteEffects.None, 0f);
        // Ghost light around the ghoul grows with the loud meter bands.
        for (int b = 0; b < LoudBands; b++)
        {
            int idx = 10 + 18 * b;
            if (idx >= meters.Length)
                break;
            float lvl = Math.Clamp((meters[idx] - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin), 0f, 1f);
            Vector2 c = new(cx + (b - 1.5f) * drawnW * 0.18f, topY + drawnH * (0.30f + 0.10f * (b % 2)));
            spriteBatch.Draw(glow, SceneUtil.RotateAround(c, new Vector2(cx, baseY), sway), null, new Color(90, 255, 130) * ((0.08f + 0.38f * lvl) * GlowScale * (0.6f + 0.4f * MathF.Sin(elapsedSeconds * 1.5f + b * 1.3f))), 0f, new Vector2(128f, 128f), new Vector2(1.6f, 1.2f) * (0.7f + 0.6f * lvl), SpriteEffects.None, 0f);
        }

        // Floating grave wisps.
        for (int i = 0; i < WispCount; i++)
        {
            Wisp w = wisps[i];
            float tw = 0.5f + 0.5f * MathF.Sin(elapsedSeconds * 0.8f + w.Phase);
            float a = (0.16f + 0.34f * tw) * (0.6f + 0.6f * pulse) * GlowScale;
            spriteBatch.Draw(glow, w.Pos, null, new Color(150, 255, 170) * a, 0f, new Vector2(128f, 128f), w.Size * (0.8f + 0.4f * tw), SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        scene?.Dispose();
        ghoul?.Dispose();
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
