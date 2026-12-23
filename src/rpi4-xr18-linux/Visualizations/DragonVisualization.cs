using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Layered sleeping dragon close-up. The head, eye, and eyelid frames are separate images.
// The eye shifts slightly over time beneath the eyelids.
sealed class DragonVisualization : IVisualization
{
    const int ScreenW = 1280;
    const int ScreenH = 720;
    const int FrameCount = 8;
    const float OpenRate = 0.04f;
    const float CloseRate = 0.08f;
    const float OpenThreshold = 0.40f;
    const float CloseThreshold = 0.35f;
    const float Zoom = 1.012f;
    const float ZoomOffsetX = -ScreenW * (Zoom - 1f) * 0.5f;
    const float ZoomOffsetY = -ScreenH * (Zoom - 1f) * 0.5f;
    const float LayerX = 300f;
    const float LayerY = 120f;
    const float BreathAmplitude = 10f;
    const float BreathRate = 0.35f;
    const float BreathDiagonal = 0.70710678f;

    readonly Texture2D[] lidFrames = new Texture2D[FrameCount];
    Texture2D? head;
    Texture2D? eye;
    SpriteBatch? spriteBatch;
    float openness;
    float elapsedSeconds;
    bool eyeOpen;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        head = LoadTexture(graphicsDevice, "dragon_head.jpg");
        eye = LoadTexture(graphicsDevice, "dragon_eye.png");
        for (int i = 0; i < FrameCount; i++)
            lidFrames[i] = LoadTexture(graphicsDevice, $"dragon_lid_{i}.png");
    }

    static Texture2D LoadTexture(GraphicsDevice graphicsDevice, string fileName)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Assets", fileName);
        using var stream = File.OpenRead(path);
        return Texture2D.FromStream(graphicsDevice, stream);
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
        if (eyeOpen)
        {
            if (level < CloseThreshold)
                eyeOpen = false;
        }
        else if (level >= OpenThreshold)
        {
            eyeOpen = true;
        }
        float target = eyeOpen ? 1f : 0f;

        if (target > openness)
            openness = Math.Min(target, openness + OpenRate * dt);
        else
            openness = Math.Max(target, openness - CloseRate * dt);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(Color.Black);

        // Slow breathing: the whole head moves back and forth from upper right to lower left.
        float breath = MathF.Sin(elapsedSeconds * BreathRate) * BreathAmplitude * BreathDiagonal;

        // Slow drift of the eye behind the eyelids.
        float eyeMoveX = MathF.Sin(elapsedSeconds * 0.47f) * 10f
            + MathF.Sin(elapsedSeconds * 0.19f + 1.1f) * 3.6f;
        float eyeMoveY = MathF.Cos(elapsedSeconds * 0.39f) * 6.4f
            + MathF.Sin(elapsedSeconds * 0.23f + 0.6f) * 2.4f;

        int frame = Math.Clamp((int)MathF.Round(openness * (FrameCount - 1)), 0, FrameCount - 1);
        Vector2 headPosition = new(ZoomOffsetX - breath, ZoomOffsetY + breath);
        Vector2 layerPosition = new(ZoomOffsetX - breath + LayerX * Zoom, ZoomOffsetY + breath + LayerY * Zoom);
        Vector2 eyePosition = new(layerPosition.X + eyeMoveX * Zoom, layerPosition.Y + eyeMoveY * Zoom);

        spriteBatch!.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(head, headPosition, null, Color.White, 0f, Vector2.Zero, Zoom, SpriteEffects.None, 0f);
        spriteBatch.Draw(eye, eyePosition, null, Color.White, 0f, Vector2.Zero, Zoom, SpriteEffects.None, 0f);
        spriteBatch.Draw(lidFrames[frame], layerPosition, null, Color.White, 0f, Vector2.Zero, Zoom, SpriteEffects.None, 0f);
        spriteBatch.End();
    }

    public void Dispose()
    {
        head?.Dispose();
        eye?.Dispose();
        for (int i = 0; i < lidFrames.Length; i++)
            lidFrames[i]?.Dispose();
        spriteBatch?.Dispose();
    }
}
