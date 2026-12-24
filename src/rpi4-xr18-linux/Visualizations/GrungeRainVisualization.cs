using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key N: 90s grunge rain on a dirty window. Rain streaks run down the glass,
// drops slide and glow with the street light, distant light flickers, and
// the old tape picture wobbles and tears on loud hits.
sealed class GrungeRainVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int StreakCount = 160;
    const int DropCount = 46;

    struct Streak
    {
        public float X;
        public float Y;
        public float Len;
        public float Speed;
    }

    struct Drop
    {
        public float X;
        public float Y;
        public float R;
        public float Speed;
        public float Wobble;
        public bool OnGlass;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Streak[] streaks = new Streak[StreakCount];
    readonly Drop[] drops = new Drop[DropCount];
    readonly Random random = new(1994);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    bool wasLoud;
    float loudAmount;
    float tear;
    float tearY;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "grunge_rain.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < StreakCount; i++)
        {
            streaks[i].X = (float)random.NextDouble() * ScreenW;
            streaks[i].Y = (float)random.NextDouble() * ScreenH;
            streaks[i].Len = 18f + (float)random.NextDouble() * 34f;
            streaks[i].Speed = 420f + (float)random.NextDouble() * 520f;
        }
        for (int i = 0; i < DropCount; i++)
        {
            drops[i].R = 3f + (float)random.NextDouble() * 7f;
            ResetDrop(ref drops[i]);
            drops[i].Y = (float)random.NextDouble() * ScreenH;
        }
    }

    void ResetDrop(ref Drop d)
    {
        d.X = (float)random.NextDouble() * ScreenW;
        d.Y = -10f - (float)random.NextDouble() * 80f;
        d.Speed = 40f + (float)random.NextDouble() * 130f;
        d.Wobble = (float)random.NextDouble() * MathF.Tau;
        d.OnGlass = random.NextDouble() < 0.65;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Tape tear on a new loud hit.
        float wasTear = tear;
        if (loud && !wasLoud)
        {
            tear = 1f;
            tearY = 200f + (float)random.NextDouble() * 320f;
        }
        if (wasTear > 0f)
            tear = MathF.Max(0f, tear - dt * 3.5f);

        // Rain falls on the glass. Loud parts bring heavier rain.
        float rainSpeed = 1f + 0.6f * loudAmount;
        for (int i = 0; i < StreakCount; i++)
        {
            Streak s = streaks[i];
            s.Y += s.Speed * rainSpeed * dt;
            s.X -= 55f * dt;
            if (s.Y > ScreenH + 40f)
            {
                s.Y = -60f;
                s.X = (float)random.NextDouble() * (ScreenW + 200f);
            }
            if (s.X < -20f)
                s.X += ScreenW + 40f;
            streaks[i] = s;
        }
        for (int i = 0; i < DropCount; i++)
        {
            Drop d = drops[i];
            d.Y += d.Speed * (d.OnGlass ? 0.4f : 1.4f) * rainSpeed * dt;
            d.X += (d.OnGlass ? MathF.Sin(elapsedSeconds * 1.2f + d.Wobble) * 6f : -60f) * dt;
            if (d.Y > ScreenH + 20f)
                ResetDrop(ref d);
            drops[i] = d;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(6, 9, 11));
        if (spriteBatch == null || scene == null || glow == null || disc == null || pixel == null)
            return;

        // Slight tape wobble of the background.
        float wobX = MathF.Sin(elapsedSeconds * 0.9f) * 1.6f + (tear > 0f ? MathF.Sin(elapsedSeconds * 120f) * 6f * tear : 0f);

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle((int)wobX - 8, -8, ScreenW + 16, ScreenH + 16), Color.White);
        // Rain streaks outside the glass.
        for (int i = 0; i < StreakCount; i++)
        {
            Streak s = streaks[i];
            float a = 0.20f + 0.22f * loudAmount;
            spriteBatch.Draw(pixel, new Vector2(s.X, s.Y), null, new Color(190, 215, 225) * a, 0.28f, new Vector2(0f, 0.5f), new Vector2(s.Len, 1.4f), SpriteEffects.None, 0f);
        }
        // Drops on the glass.
        for (int i = 0; i < DropCount; i++)
        {
            Drop d = drops[i];
            if (!d.OnGlass)
                continue;
            spriteBatch.Draw(disc, new Vector2(d.X, d.Y), null, new Color(200, 225, 235) * 0.55f, 0f, new Vector2(128f, 128f), new Vector2(d.R / 128f, d.R * 1.35f / 128f), SpriteEffects.None, 0f);
            spriteBatch.Draw(disc, new Vector2(d.X - d.R * 0.3f, d.Y - d.R * 0.35f), null, new Color(255, 255, 255) * 0.5f, 0f, new Vector2(128f, 128f), new Vector2(d.R * 0.3f / 128f, d.R * 0.3f / 128f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        // Warm street light glow through the wet glass.
        float flick = 0.85f + 0.15f * MathF.Sin(elapsedSeconds * 7.3f) * MathF.Sin(elapsedSeconds * 2.1f);
        spriteBatch.Draw(glow, new Vector2(360f, 300f), null, new Color(255, 150, 80) * ((0.12f + 0.18f * loudAmount) * flick), 0f, new Vector2(128f, 128f), new Vector2(4.4f, 4.0f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(980f, 360f), null, new Color(90, 200, 220) * ((0.08f + 0.16f * loudAmount) * flick), 0f, new Vector2(128f, 128f), new Vector2(3.8f, 3.6f), SpriteEffects.None, 0f);
        // Drops that fall outside the glass glow as soft points.
        for (int i = 0; i < DropCount; i++)
        {
            Drop d = drops[i];
            if (d.OnGlass)
                continue;
            spriteBatch.Draw(glow, new Vector2(d.X, d.Y), null, new Color(210, 235, 245) * (0.20f + 0.20f * loudAmount), 0f, new Vector2(128f, 128f), d.R / 90f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Tape tear lines and scan bars.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied);
        if (tear > 0f)
        {
            byte ta = (byte)(Math.Clamp(tear, 0f, 1f) * 150f);
            for (int b = 0; b < 7; b++)
            {
                int y = (int)tearY + (b - 3) * 7 + (int)(MathF.Sin(elapsedSeconds * 80f + b) * 4f);
                spriteBatch.Draw(pixel, new Rectangle(0, y, ScreenW, 2 + (b % 2) * 2), new Color((byte)230, (byte)240, (byte)245, ta));
            }
        }
        int barY = (int)((elapsedSeconds * 60f) % (ScreenH + 100)) - 50;
        spriteBatch.Draw(pixel, new Rectangle(0, barY, ScreenW, 20), new Color((byte)0, (byte)0, (byte)0, (byte)30));
        // Dim cold grunge grade.
        byte edge = (byte)(50 + (int)(30f * loudAmount));
        spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, 40), new Color((byte)0, (byte)0, (byte)0, edge));
        spriteBatch.Draw(pixel, new Rectangle(0, ScreenH - 40, ScreenW, 40), new Color((byte)0, (byte)0, (byte)0, edge));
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
