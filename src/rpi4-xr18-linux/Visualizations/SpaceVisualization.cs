using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key 7: planet horizon with an aurora made from the mixer meters, shooting
// stars while loud, a space station, and a rare small saucer crossing the sky.
sealed class SpaceVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int StarCount = 170;
    const int AuroraCols = 24;
    const int StreakCount = 3;

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    sealed class Streak
    {
        public bool Active;
        public Vector2 Start;
        public Vector2 Dir;
        public float Age;
        public float Speed;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    static readonly Color[] AuroraColors =
    {
        new Color(60, 255, 150),
        new Color(40, 200, 255),
        new Color(150, 90, 255),
    };
    readonly Star[] stars = new Star[StarCount];
    readonly float[] aurora = new float[AuroraCols];
    readonly Streak[] streaks = new Streak[StreakCount];
    readonly Random random = new(7171);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? station;
    Texture2D? saucer;
    Texture2D? pixel;
    float elapsedSeconds;
    float nextStreak = 2f;
    bool loud;
    float loudAmount;
    float saucerX;
    float saucerY;
    float saucerAge;
    bool saucerActive;
    float saucerCooldown = 35f;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        station = SceneUtil.Load(graphicsDevice, "space_station.png");
        saucer = SceneUtil.Load(graphicsDevice, "fly_ufo.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 10f + (float)random.NextDouble() * 560f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 2f + (float)random.NextDouble() * 4.5f;
        }
        for (int i = 0; i < StreakCount; i++)
            streaks[i] = new Streak();
        saucerCooldown = 35f + (float)random.NextDouble() * 25f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Aurora columns: each column uses a group of four mixer meters.
        int n = Math.Min(meters.Length, AuroraCols * 4);
        for (int i = 0; i < AuroraCols; i++)
        {
            int peak = Meters.ValueMin;
            for (int k = 0; k < 4; k++)
            {
                int idx = i * 4 + k;
                if (idx < n && meters[idx] > peak)
                    peak = meters[idx];
            }
            float v = (peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin);
            aurora[i] += (v - aurora[i]) * MathF.Min(1f, dt * 6f);
        }

        // Shooting stars while the music is loud.
        if (loud && elapsedSeconds >= nextStreak)
        {
            for (int s = 0; s < StreakCount; s++)
            {
                if (streaks[s].Active)
                    continue;
                streaks[s].Active = true;
                streaks[s].Age = 0f;
                streaks[s].Start = new Vector2(150f + (float)random.NextDouble() * 1000f, 20f + (float)random.NextDouble() * 200f);
                float ang = 2.2f + (float)random.NextDouble() * 0.7f;
                streaks[s].Dir = new Vector2(MathF.Cos(ang), MathF.Sin(ang));
                streaks[s].Speed = 700f + (float)random.NextDouble() * 400f;
                break;
            }
            nextStreak = elapsedSeconds + 1.4f + (float)random.NextDouble() * 2.4f;
        }
        for (int s = 0; s < StreakCount; s++)
        {
            Streak st = streaks[s];
            if (!st.Active)
                continue;
            st.Age += dt;
            if (st.Age > 1.0f)
                st.Active = false;
        }

        // Rare small saucer.
        if (!saucerActive)
        {
            saucerCooldown -= dt;
            if (saucerCooldown <= 0f)
            {
                saucerActive = true;
                saucerAge = 0f;
                saucerX = ScreenW + 70f;
                saucerY = 95f + (float)random.NextDouble() * 70f;
            }
        }
        if (saucerActive)
        {
            saucerAge += dt;
            saucerX -= (150f + 40f * MathF.Sin(saucerAge * 2f)) * dt;
            if (saucerX < -80f)
            {
                saucerActive = false;
                saucerCooldown = 55f + (float)random.NextDouble() * 25f;
            }
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(3, 5, 12));
        if (spriteBatch == null || pixel == null)
            return;

        // Stars, planet glow and aurora.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.6f + stars[i].Phase * 0.13f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(205, 220, 255) * ((0.28f + 0.5f * tw) * (0.8f + 0.35f * loudAmount)), 0f,
                new Vector2(128f, 128f), stars[i].Size / 128f, SpriteEffects.None, 0f);
        }
        // Atmosphere glow around the planet rim.
        spriteBatch.Draw(glow, new Vector2(640f, 2240f), null, new Color(70, 140, 255) * (0.30f + 0.22f * loudAmount), 0f,
            new Vector2(128f, 128f), 1900f / 128f, SpriteEffects.None, 0f);

        // Aurora curtains from the meters.
        for (int row = 0; row < 3; row++)
        {
            for (int i = 0; i < AuroraCols; i++)
            {
                float v = aurora[i];
                float x = 70f + i * 49f;
                float baseY = 150f + row * 85f;
                float sway = MathF.Sin(elapsedSeconds * 0.5f + i * 0.5f + row * 1.4f);
                float y = baseY + sway * 28f - v * 55f * (row + 1) * 0.6f;
                float height = (110f + 300f * v) * (1f - row * 0.18f);
                float bright = (0.35f + 0.65f * loudAmount) * (0.10f + 0.42f * v);
                spriteBatch.Draw(glow, new Vector2(x, y + height * 0.35f), null, AuroraColors[row] * bright, 0f,
                    new Vector2(128f, 128f), new Vector2(100f / 128f, height / 128f), SpriteEffects.None, 0f);
                spriteBatch.Draw(glow, new Vector2(x + 10f, y + height * 0.15f), null, AuroraColors[row] * (bright * 0.5f), 0f,
                    new Vector2(128f, 128f), new Vector2(52f / 128f, height * 0.6f / 128f), SpriteEffects.None, 0f);
            }
        }
        spriteBatch.End();

        // Planet and space station.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(disc, new Vector2(640f, 2240f), null, new Color(7, 13, 27), 0f,
            new Vector2(128f, 128f), 1600f / 120f, SpriteEffects.None, 0f);
        spriteBatch.Draw(station, new Vector2(210f, 130f), null, Color.White, -0.15f + MathF.Sin(elapsedSeconds * 0.07f) * 0.08f,
            new Vector2(130f, 60f), 0.72f, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Shooting stars, horizon light and the saucer's glow.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int s = 0; s < StreakCount; s++)
        {
            Streak st = streaks[s];
            if (!st.Active)
                continue;
            float a = 1f - st.Age;
            Vector2 head = st.Start + st.Dir * (st.Speed * st.Age);
            Vector2 tail = head - st.Dir * 110f;
            SceneUtil.DrawLine(spriteBatch, pixel, tail, head, new Color(220, 235, 255) * (0.9f * a), 3f);
            spriteBatch.Draw(glow, head, null, new Color(220, 235, 255) * a, 0f,
                new Vector2(128f, 128f), 0.25f, SpriteEffects.None, 0f);
        }
        spriteBatch.Draw(glow, new Vector2(640f, 645f), null, new Color(60, 150, 255) * (0.18f + 0.12f * loudAmount), 0f,
            new Vector2(128f, 128f), new Vector2(14f, 1.0f), SpriteEffects.None, 0f);
        if (saucerActive)
        {
            spriteBatch.Draw(glow, new Vector2(saucerX, saucerY), null, new Color(140, 170, 220) * 0.35f, 0f,
                new Vector2(128f, 128f), 0.55f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Saucer silhouette.
        if (saucerActive)
        {
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
            spriteBatch.Draw(saucer, new Vector2(saucerX, saucerY), null, Color.White, 0.12f + MathF.Sin(saucerAge * 1.6f) * 0.05f,
                new Vector2(64f, 64f), 0.4f, SpriteEffects.None, 0f);
            spriteBatch.End();
        }
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        station?.Dispose();
        saucer?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
