using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key I: neon cyberpunk city in the rain. Rain falls, neon signs pulse with the
// meters and wet road reflections glow while the music is loud.
sealed class NeonCityVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int DropCount = 220;
    const int SignCount = 6;

    struct Drop
    {
        public float X;
        public float Y;
        public float Speed;
        public float Len;
    }

    struct Sign
    {
        public Vector2 Pos;
        public Color Color;
        public float SizeX;
        public float SizeY;
        public float Phase;
        public int Meter;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Drop[] drops = new Drop[DropCount];
    readonly Sign[] signs = new Sign[SignCount];
    readonly float[] bands = new float[4];
    readonly Random random = new(9191);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    float streakTimer = 3f;
    float streakX;
    float streakSpeed;
    float streakAge = -1f;
    float streakY;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "city_scene.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < DropCount; i++)
        {
            drops[i].X = (float)random.NextDouble() * (ScreenW + 200f) - 100f;
            drops[i].Y = (float)random.NextDouble() * ScreenH;
            drops[i].Speed = 850f + (float)random.NextDouble() * 650f;
            drops[i].Len = 16f + (float)random.NextDouble() * 30f;
        }

        signs[0] = new Sign { Pos = new Vector2(250f, 360f), Color = new Color(255, 60, 220), SizeX = 2.4f, SizeY = 1.4f, Phase = 0.3f, Meter = 0 };
        signs[1] = new Sign { Pos = new Vector2(390f, 500f), Color = new Color(60, 220, 255), SizeX = 1.8f, SizeY = 0.9f, Phase = 1.4f, Meter = 1 };
        signs[2] = new Sign { Pos = new Vector2(900f, 300f), Color = new Color(255, 150, 50), SizeX = 2.2f, SizeY = 1.3f, Phase = 2.2f, Meter = 2 };
        signs[3] = new Sign { Pos = new Vector2(1040f, 470f), Color = new Color(255, 70, 160), SizeX = 2.0f, SizeY = 1.1f, Phase = 3.1f, Meter = 3 };
        signs[4] = new Sign { Pos = new Vector2(700f, 340f), Color = new Color(70, 230, 255), SizeX = 1.1f, SizeY = 0.7f, Phase = 4.0f, Meter = 1 };
        signs[5] = new Sign { Pos = new Vector2(560f, 420f), Color = new Color(120, 110, 255), SizeX = 1.0f, SizeY = 0.6f, Phase = 5.2f, Meter = 0 };
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Four frequency bands from the mixer meters drive the neon signs.
        int n = meters.Length;
        for (int b = 0; b < 4; b++)
        {
            int first = 10 + b * 18;
            int last = Math.Min(first + 18, n);
            int peak = Meters.ValueMin;
            for (int m = first; m < last; m++)
            {
                if (meters[m] > peak)
                    peak = meters[m];
            }
            float v = (peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin);
            bands[b] += (Math.Clamp(v, 0f, 1f) - bands[b]) * MathF.Min(1f, dt * 10f);
        }

        float boost = 1f + 0.35f * loudAmount;
        for (int i = 0; i < DropCount; i++)
        {
            drops[i].Y += drops[i].Speed * boost * dt;
            drops[i].X += drops[i].Speed * 0.12f * dt;
            if (drops[i].Y > ScreenH + 40f)
            {
                drops[i].Y = -40f - (float)random.NextDouble() * 120f;
                drops[i].X = (float)random.NextDouble() * (ScreenW + 300f) - 260f;
            }
        }

        // Passing car light streak on the wet road.
        if (streakAge < 0f)
        {
            streakTimer -= dt;
            if (streakTimer <= 0f)
            {
                streakTimer = 3.5f + (float)random.NextDouble() * 5f;
                streakAge = 0f;
                streakY = 610f + (float)random.NextDouble() * 75f;
                bool right = random.Next(2) == 0;
                streakX = right ? -160f : ScreenW + 160f;
                streakSpeed = (right ? 1f : -1f) * (620f + (float)random.NextDouble() * 500f);
            }
        }
        else
        {
            streakAge += dt;
            streakX += streakSpeed * dt;
            if (streakAge > 2.2f || streakX < -260f || streakX > ScreenW + 260f)
                streakAge = -1f;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(4, 5, 12));
        if (spriteBatch == null || scene == null || glow == null || pixel == null)
            return;

        // City photo.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        spriteBatch.End();

        // Neon sign glow, wet road reflections and fog.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < SignCount; i++)
        {
            Sign s = signs[i];
            float b = bands[s.Meter];
            float flicker = 0.75f + 0.25f * MathF.Sin(elapsedSeconds * (9f + i) + s.Phase);
            float pulse = (0.10f + 0.42f * b) * flicker;
            spriteBatch.Draw(glow, s.Pos, null, s.Color * pulse, 0f, new Vector2(128f, 128f), new Vector2(s.SizeX, s.SizeY), SpriteEffects.None, 0f);
            // Reflection below on the wet road.
            float ry = 540f + (s.Pos.Y - 250f) * 0.55f;
            float rx = s.Pos.X * 0.85f + 640f * 0.15f;
            float reflectA = (0.06f + 0.30f * b * (0.5f + 0.5f * loudAmount)) * flicker;
            spriteBatch.Draw(glow, new Vector2(rx, ry), null, s.Color * reflectA, 0f, new Vector2(128f, 128f), new Vector2(s.SizeX * 0.85f, 2.6f), SpriteEffects.None, 0f);
        }
        // Low fog over the road.
        spriteBatch.Draw(glow, new Vector2(640f, 660f), null, new Color(90, 60, 160) * (0.12f + 0.14f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(13f, 2.2f), SpriteEffects.None, 0f);
        // Car light streak.
        if (streakAge >= 0f)
        {
            float a = MathF.Sin(Math.Clamp(streakAge / 2.2f, 0f, 1f) * MathF.PI);
            float dir = streakSpeed > 0f ? 1f : -1f;
            spriteBatch.Draw(glow, new Vector2(streakX, streakY), null, new Color(255, 60, 50) * (0.55f * a), 0f, new Vector2(128f, 128f), new Vector2(2.6f, 0.28f), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, new Vector2(streakX + dir * 26f, streakY - 8f), null, new Color(255, 245, 220) * (0.7f * a), 0f, new Vector2(128f, 128f), new Vector2(1.6f, 0.22f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Rain streaks.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float rainA = 0.10f + 0.22f * loudAmount;
        for (int i = 0; i < DropCount; i++)
        {
            Vector2 p0 = new(drops[i].X, drops[i].Y);
            Vector2 p1 = new(drops[i].X - drops[i].Len * 0.12f, drops[i].Y - drops[i].Len);
            SceneUtil.DrawLine(spriteBatch, pixel, p1, p0, new Color(170, 220, 255) * rainA, 1.4f);
        }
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
