using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key E: stage blinder rig. Banks of lamps flash on the truss when the music is loud.
sealed class BlindersVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const float BankY = 152f;
    static readonly float[] BankX = { 140f, 340f, 540f, 740f, 940f, 1140f };

    static readonly Color[] WhitePixelData = { Color.White };
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(5, 4, 5));
        if (spriteBatch == null || glow == null || pixel == null)
            return;

        // Stage floor, truss and lamp housings.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        spriteBatch.Draw(pixel, new Rectangle(0, 640, ScreenW, 80), new Color(10, 9, 12));
        spriteBatch.Draw(pixel, new Rectangle(0, 88, ScreenW, 34), new Color(16, 15, 19));
        spriteBatch.Draw(pixel, new Rectangle(0, 84, ScreenW, 4), new Color(36, 34, 42));
        spriteBatch.Draw(pixel, new Rectangle(0, 118, ScreenW, 4), new Color(36, 34, 42));
        for (int x = 0; x < ScreenW; x += 56)
        {
            SceneUtil.DrawLine(spriteBatch, pixel, new Vector2(x, 118f), new Vector2(x + 28f, 92f), new Color(30, 28, 36), 3f);
            SceneUtil.DrawLine(spriteBatch, pixel, new Vector2(x + 28f, 118f), new Vector2(x + 56f, 92f), new Color(30, 28, 36), 3f);
        }
        for (int i = 0; i < BankX.Length; i++)
        {
            int bx = (int)BankX[i];
            spriteBatch.Draw(pixel, new Rectangle(bx - 78, 122, 156, 66), new Color(24, 22, 27));
            spriteBatch.Draw(pixel, new Rectangle(bx - 70, 128, 140, 54), new Color(12, 11, 14));
        }
        spriteBatch.End();

        // Lamps, bloom and floor spill.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < BankX.Length; i++)
        {
            float phase = elapsedSeconds * (5f + 6f * loudAmount) + i * 0.85f;
            float wave = 0.5f + 0.5f * MathF.Sin(phase);
            float strike = wave * wave * wave * wave;
            float brightness = 0.10f + loudAmount * (0.20f + 0.95f * strike);
            if (brightness > 1f)
                brightness = 1f;
            for (int k = -1; k <= 1; k++)
            {
                Vector2 bulb = new(BankX[i] + k * 44f, BankY);
                spriteBatch.Draw(glow, bulb, null, new Color(255, 235, 190) * MathF.Min(1f, brightness * 1.2f), 0f, new Vector2(128f, 128f), 0.34f, SpriteEffects.None, 0f);
            }
            spriteBatch.Draw(glow, new Vector2(BankX[i], BankY), null, new Color(255, 220, 160) * (0.30f * brightness), 0f, new Vector2(128f, 128f), new Vector2(2.4f + 1.2f * loudAmount * strike, 2.0f + 1.0f * loudAmount * strike), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, new Vector2(BankX[i], 680f), null, new Color(255, 215, 160) * (0.22f * brightness), 0f, new Vector2(128f, 128f), new Vector2(2.8f, 0.9f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
