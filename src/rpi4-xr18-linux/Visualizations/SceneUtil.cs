using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Shared helpers for the scene visualizations on keys 4 to 9.
static class SceneUtil
{
    public const int ScreenW = 1280;
    public const int ScreenH = 720;
    public const float LoudThreshold = 0.40f;
    public const float QuietThreshold = 0.35f;

    public static Texture2D Load(GraphicsDevice graphicsDevice, string fileName)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Assets", fileName);
        using var stream = File.OpenRead(path);
        return Texture2D.FromStream(graphicsDevice, stream);
    }

    public static float PeakLevel(ReadOnlySpan<int> meters)
    {
        int peak = Meters.ValueMin;
        for (int i = 0; i < meters.Length; i++)
        {
            if (meters[i] > peak)
                peak = meters[i];
        }
        return (peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin);
    }

    // Updates the loud flag with hysteresis and eases the loud amount between 0 and 1.
    public static void UpdateLoud(float level, float dt, ref bool loud, ref float loudAmount, float fadeInSeconds = 0.4f, float fadeOutSeconds = 0.8f)
    {
        if (loud)
        {
            if (level < QuietThreshold)
                loud = false;
        }
        else if (level >= LoudThreshold)
        {
            loud = true;
        }
        float target = loud ? 1f : 0f;
        float rate = dt / (loud ? fadeInSeconds : fadeOutSeconds);
        if (loudAmount < target)
            loudAmount = MathF.Min(target, loudAmount + rate);
        else
            loudAmount = MathF.Max(target, loudAmount - rate);
    }

    public static Vector2 RotateAround(Vector2 p, Vector2 pivot, float angle)
    {
        float dx = p.X - pivot.X;
        float dy = p.Y - pivot.Y;
        float c = MathF.Cos(angle);
        float s = MathF.Sin(angle);
        return new Vector2(pivot.X + dx * c - dy * s, pivot.Y + dx * s + dy * c);
    }

    public static void DrawLine(SpriteBatch spriteBatch, Texture2D pixel, Vector2 a, Vector2 b, Color color, float width)
    {
        Vector2 d = b - a;
        float len = d.Length();
        if (len < 0.01f)
            return;
        spriteBatch.Draw(pixel, a, null, color, MathF.Atan2(d.Y, d.X), new Vector2(0f, 0.5f), new Vector2(len, width), SpriteEffects.None, 0f);
    }
}
