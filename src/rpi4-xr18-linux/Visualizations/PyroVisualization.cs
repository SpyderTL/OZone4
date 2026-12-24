using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key A: row of flame jets along the stage edge. Loudness makes the flames rise.
sealed class PyroVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int JetCount = 9;
    const int EmberCount = 80;

    struct Ember
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Ember[] embers = new Ember[EmberCount];
    readonly float[] jetPhase = new float[JetCount];
    readonly Random random = new(4711);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    float emberAccumulator;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
        for (int i = 0; i < JetCount; i++)
            jetPhase[i] = (float)random.NextDouble() * MathF.Tau;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        emberAccumulator += dt * (5f + 75f * loudAmount);
        while (emberAccumulator >= 1f)
        {
            emberAccumulator -= 1f;
            SpawnEmber();
        }
        for (int i = 0; i < EmberCount; i++)
        {
            if (!embers[i].Active)
                continue;
            embers[i].Age += dt;
            if (embers[i].Age >= embers[i].Life)
            {
                embers[i].Active = false;
                continue;
            }
            embers[i].Pos += embers[i].Vel * dt;
            embers[i].Vel.X += MathF.Sin(elapsedSeconds * 2.3f + i) * 18f * dt;
        }
    }

    void SpawnEmber()
    {
        int slot = -1;
        for (int i = 0; i < EmberCount; i++)
        {
            if (!embers[i].Active)
            {
                slot = i;
                break;
            }
        }
        if (slot < 0)
            return;
        embers[slot].Active = true;
        embers[slot].Pos = new Vector2(110f + (float)random.NextDouble() * (ScreenW - 220f), 630f - (float)random.NextDouble() * 40f);
        embers[slot].Vel = new Vector2(((float)random.NextDouble() - 0.5f) * 60f, -(70f + (float)random.NextDouble() * 140f) * (0.5f + loudAmount));
        embers[slot].Age = 0f;
        embers[slot].Life = 1.2f + (float)random.NextDouble() * 1.5f;
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(10, 5, 4));
        if (spriteBatch == null || glow == null)
            return;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 690f), null, new Color(140, 45, 18) * (0.30f + 0.35f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(10f, 2.2f), SpriteEffects.None, 0f);
        for (int i = 0; i < JetCount; i++)
        {
            float x = 130f + i * (1020f / (JetCount - 1));
            float e = loudAmount * (0.65f + 0.35f * MathF.Sin(elapsedSeconds * 2.2f - i * 0.7f));
            float flicker = 18f * MathF.Sin(elapsedSeconds * 17f + jetPhase[i]) + 12f * MathF.Sin(elapsedSeconds * 29f + i * 2.1f);
            float h = MathF.Max(60f, 95f + e * 390f + flicker * (0.4f + loudAmount));
            int blobs = 10;
            for (int j = 0; j < blobs; j++)
            {
                float t = j / (float)(blobs - 1);
                float y = 666f - h * t;
                float wob = MathF.Sin(elapsedSeconds * (7f + 4f * loudAmount) + jetPhase[i] + t * 5f) * (5f + 26f * t);
                float x2 = x + wob * (0.35f + 0.65f * e);
                float size = (46f - 28f * t) * (0.5f + 0.5f * e);
                float outerA = 0.34f * (0.4f + 0.6f * e);
                spriteBatch.Draw(glow, new Vector2(x2, y), null, new Color(255, 70, 15) * outerA, 0f, new Vector2(128f, 128f), size * 1.9f / 128f, SpriteEffects.None, 0f);
                spriteBatch.Draw(glow, new Vector2(x2, y + 4f), null, new Color(255, 185, 70) * (outerA * 1.4f), 0f, new Vector2(128f, 128f), size * 0.9f / 128f, SpriteEffects.None, 0f);
                if (t < 0.5f)
                    spriteBatch.Draw(glow, new Vector2(x2, y + 6f), null, new Color(255, 240, 205) * (outerA * 1.2f), 0f, new Vector2(128f, 128f), size * 0.45f / 128f, SpriteEffects.None, 0f);
            }
            spriteBatch.Draw(glow, new Vector2(x, 666f), null, new Color(255, 120, 40) * (0.35f + 0.55f * e), 0f, new Vector2(128f, 128f), 0.32f, SpriteEffects.None, 0f);
        }
        for (int i = 0; i < EmberCount; i++)
        {
            if (!embers[i].Active)
                continue;
            float t = embers[i].Age / embers[i].Life;
            float a = MathF.Sin(t * MathF.PI) * (0.45f + 0.55f * loudAmount);
            spriteBatch.Draw(glow, embers[i].Pos, null, new Color(255, 160, 60) * a, 0f, new Vector2(128f, 128f), 0.10f, SpriteEffects.None, 0f);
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
