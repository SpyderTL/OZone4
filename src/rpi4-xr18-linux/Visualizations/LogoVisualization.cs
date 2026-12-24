using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key H: band logo on a black screen. It glitches every few seconds.
sealed class LogoVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int Bands = 22;
    const float LogoWidth = 900f;
    const float GlitchMinSeconds = 2.5f;
    const float GlitchMaxSeconds = 4.5f;
    const float GlitchMinHold = 0.12f;
    const float GlitchMaxHold = 0.30f;

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Random random = new(8181);
    readonly float[] bandOffset = new float[Bands];
    SpriteBatch? spriteBatch;
    Texture2D? logo;
    Texture2D? pixel;
    float glitchCooldown = 2f;
    float glitchTimer;
    float stepTimer;
    float splitOffset;
    bool glitching;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        logo = SceneUtil.Load(graphicsDevice, "band_logo.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
        glitchCooldown = GlitchMinSeconds + (float)random.NextDouble() * (GlitchMaxSeconds - GlitchMinSeconds);
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);

        if (glitching)
        {
            glitchTimer -= dt;
            stepTimer -= dt;
            if (stepTimer <= 0f)
            {
                stepTimer = 0.035f;
                RollGlitchStep();
            }
            if (glitchTimer <= 0f)
            {
                glitching = false;
                glitchCooldown = GlitchMinSeconds + (float)random.NextDouble() * (GlitchMaxSeconds - GlitchMinSeconds);
            }
        }
        else
        {
            glitchCooldown -= dt;
            if (glitchCooldown <= 0f)
            {
                glitching = true;
                glitchTimer = GlitchMinHold + (float)random.NextDouble() * (GlitchMaxHold - GlitchMinHold);
                stepTimer = 0f;
            }
        }
    }

    void RollGlitchStep()
    {
        splitOffset = 6f + (float)random.NextDouble() * 12f;
        for (int b = 0; b < Bands; b++)
        {
            double r = random.NextDouble();
            if (r < 0.45)
                bandOffset[b] = 0f;
            else if (r < 0.85)
                bandOffset[b] = ((float)random.NextDouble() * 2f - 1f) * 60f;
            else
                bandOffset[b] = ((float)random.NextDouble() * 2f - 1f) * 170f;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(Color.Black);
        if (spriteBatch == null || logo == null)
            return;

        float scale = LogoWidth / logo.Width;
        float destW = LogoWidth;
        float destH = logo.Height * scale;
        float left = (ScreenW - destW) * 0.5f;
        float top = (ScreenH - destH) * 0.5f;
        float bandH = destH / Bands;

        if (!glitching)
        {
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
            spriteBatch.Draw(logo, new Rectangle((int)left, (int)top, (int)destW, (int)destH), Color.White);
            spriteBatch.End();
            return;
        }

        // Glitch frame: shifted horizontal bands, color split and thin black tear lines.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.PointClamp);
        for (int b = 0; b < Bands; b++)
        {
            float sx = left + bandOffset[b];
            int sy = (int)(b * logo.Height / (float)Bands);
            int sh = (int)((b + 1) * logo.Height / (float)Bands) - sy;
            Rectangle src = new(0, sy, logo.Width, sh);
            int dy = (int)(top + b * bandH);
            int dh = (int)MathF.Ceiling(bandH);
            spriteBatch.Draw(logo, new Rectangle((int)sx, dy, (int)destW, dh), src, Color.White);
        }
        spriteBatch.End();

        // Color split copies out to the sides.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.PointClamp);
        for (int b = 0; b < Bands; b++)
        {
            if (bandOffset[b] == 0f)
                continue;
            float sx = left + bandOffset[b];
            int sy = (int)(b * logo.Height / (float)Bands);
            int sh = (int)((b + 1) * logo.Height / (float)Bands) - sy;
            Rectangle src = new(0, sy, logo.Width, sh);
            int dy = (int)(top + b * bandH);
            int dh = (int)MathF.Ceiling(bandH);
            Color red = new(255, 30, 30);
            Color cyan = new(30, 220, 255);
            spriteBatch.Draw(logo, new Rectangle((int)(sx - splitOffset), dy, (int)destW, dh), src, red * 0.8f);
            spriteBatch.Draw(logo, new Rectangle((int)(sx + splitOffset), dy, (int)destW, dh), src, cyan * 0.8f);
        }
        spriteBatch.End();

        // Tear lines across parts of the logo.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.PointClamp);
        for (int i = 0; i < 5; i++)
        {
            int y = (int)(top + (float)random.NextDouble() * destH);
            int w = 120 + random.Next(460);
            int x = (int)(left + (float)random.NextDouble() * (destW - w));
            spriteBatch.Draw(pixel, new Rectangle(x, y, w, 2 + random.Next(3)), Color.Black);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        logo?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
