using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key L: 90s grunge band rehearsal in a dark garage. Dust drifts in the
// haze, a bare bulb flickers, a smoky glow pulses with loudness and the
// picture shakes on loud hits like a worn camera.
sealed class GrungeGarageVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int DustCount = 120;
    const float BulbX = 640f;
    const float BulbY = 130f;

    struct Dust
    {
        public Vector2 Pos;
        public float Phase;
        public float Speed;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Dust[] dust = new Dust[DustCount];
    readonly Random random = new(2020);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    float flicker = 1f;
    float nextFlickerAt;
    bool loud;
    float loudAmount;
    float shake;
    float hitAge = 10f;
    float hitPhase;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "grunge_garage.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < DustCount; i++)
        {
            dust[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, (float)random.NextDouble() * ScreenH);
            dust[i].Phase = (float)random.NextDouble() * MathF.Tau;
            dust[i].Speed = 5f + (float)random.NextDouble() * 16f;
            dust[i].Size = 0.025f + (float)random.NextDouble() * 0.05f;
        }
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        bool wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Bare bulb flicker.
        if (elapsedSeconds >= nextFlickerAt)
        {
            flicker = 0.45f + (float)random.NextDouble() * 0.55f;
            nextFlickerAt = elapsedSeconds + 0.06f + (float)random.NextDouble() * 0.35f;
        }

        // Loud hit kicks the camera.
        if (loud)
            hitAge += dt;
        if (loud && !wasLoud)
        {
            hitAge = 0f;
            hitPhase = (float)random.NextDouble() * MathF.Tau;
        }
        float kick = hitAge < 0.5f ? MathF.Sin(hitAge / 0.5f * MathF.PI) * (0.6f + 0.4f * loudAmount) : 0f;
        shake = kick * 5f;

        for (int i = 0; i < DustCount; i++)
        {
            Dust d = dust[i];
            d.Pos.X += (MathF.Sin(elapsedSeconds * 0.5f + d.Phase) * 14f - 5f) * dt;
            d.Pos.Y += (MathF.Sin(elapsedSeconds * 0.3f + d.Phase * 1.3f) * 8f - d.Speed * 0.35f) * dt;
            if (d.Pos.Y < -10f)
            {
                d.Pos.Y = ScreenH + 10f;
                d.Pos.X = (float)random.NextDouble() * ScreenW;
            }
            if (d.Pos.X < -10f)
                d.Pos.X = ScreenW + 10f;
            dust[i] = d;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(6, 7, 5));
        if (spriteBatch == null || scene == null || glow == null || pixel == null)
            return;

        float ox = shake > 0f ? MathF.Cos(elapsedSeconds * 91f + hitPhase) * shake : 0f;
        float oy = shake > 0f ? MathF.Sin(elapsedSeconds * 73f + hitPhase) * shake : 0f;
        Rectangle screen = new((int)ox, (int)oy, ScreenW, ScreenH);

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        // Draw the scene a little larger than the screen so the shake shows no edge.
        spriteBatch.Draw(scene, new Rectangle(-8, -8, ScreenW + 16, ScreenH + 16), Color.White);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        // Hanging bulb light and cone of dust in the haze.
        float bulbA = (0.35f + 0.35f * loudAmount) * flicker;
        spriteBatch.Draw(glow, new Vector2(BulbX, BulbY), null, new Color(255, 220, 150) * bulbA, 0f, new Vector2(128f, 128f), new Vector2(2.6f, 2.6f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(BulbX, BulbY), null, new Color(255, 245, 210) * (bulbA * 0.8f), 0f, new Vector2(128f, 128f), 0.9f, SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(BulbX, 420f), null, new Color(255, 190, 110) * (0.10f * flicker), 0f, new Vector2(128f, 128f), new Vector2(4.2f, 5.2f), SpriteEffects.None, 0f);
        // Grunge amber haze across the room.
        spriteBatch.Draw(glow, new Vector2(640f, 620f), null, new Color(180, 140, 80) * (0.10f + 0.18f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(12f, 2.6f), SpriteEffects.None, 0f);
        // Amp glow at the bottom reacts to loudness.
        spriteBatch.Draw(glow, new Vector2(300f, 690f), null, new Color(255, 90, 60) * (0.06f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(3.4f, 1.4f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(980f, 690f), null, new Color(255, 90, 60) * (0.06f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(3.4f, 1.4f), SpriteEffects.None, 0f);

        for (int i = 0; i < DustCount; i++)
        {
            Dust d = dust[i];
            float tw = 0.4f + 0.6f * MathF.Sin(elapsedSeconds * 1.8f + d.Phase);
            float distFade = 1f - MathF.Min(1f, MathF.Abs(d.Pos.Y - BulbY) / 620f) * 0.6f;
            float a = (0.10f + 0.30f * MathF.Max(0f, tw)) * distFade * flicker;
            spriteBatch.Draw(glow, d.Pos + new Vector2(ox, oy), null, new Color(255, 230, 190) * a, 0f, new Vector2(128f, 128f), d.Size, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Scanline grain bands, dim and slow, for a worn VHS look.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied);
        int bandY = (int)(elapsedSeconds * 90f) % (ScreenH + 120) - 60;
        spriteBatch.Draw(pixel, new Rectangle(0, bandY, ScreenW, 28), new Color((byte)0, (byte)0, (byte)0, (byte)28));
        spriteBatch.Draw(pixel, new Rectangle(0, bandY + 34, ScreenW, 6), new Color((byte)255, (byte)255, (byte)255, (byte)10));
        // Dark vignette corners.
        float vig = 0.16f + 0.10f * loudAmount;
        byte va = (byte)(Math.Clamp(vig, 0f, 1f) * 255f);
        spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, 46), new Color((byte)0, (byte)0, (byte)0, va));
        spriteBatch.Draw(pixel, new Rectangle(0, ScreenH - 46, ScreenW, 46), new Color((byte)0, (byte)0, (byte)0, va));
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
