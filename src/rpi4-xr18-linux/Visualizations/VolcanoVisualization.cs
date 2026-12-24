using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key J: erupting volcano at night. Embers fly from the crater, the lava river
// glows with low meters and the eruption flares when the music is loud.
sealed class VolcanoVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int EmberCount = 180;
    const float CraterX = 632f;
    const float CraterY = 325f;

    struct Ember
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
        public float Size;
        public float Seed;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Ember[] embers = new Ember[EmberCount];
    readonly Random random = new(4242);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    float elapsedSeconds;
    float spawnAccumulator;
    float lavaLevel;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "volcano_scene.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        for (int i = 0; i < EmberCount; i++)
            embers[i] = new Ember();
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Low meters (10 to 40) drive the lava glow.
        int last = Math.Min(41, meters.Length);
        int peak = Meters.ValueMin;
        for (int m = 10; m < last; m++)
        {
            if (meters[m] > peak)
                peak = meters[m];
        }
        float lv = Math.Clamp((peak - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin), 0f, 1f);
        lavaLevel += (lv - lavaLevel) * MathF.Min(1f, dt * 8f);

        spawnAccumulator += dt * (8f + 150f * loudAmount);
        while (spawnAccumulator >= 1f)
        {
            spawnAccumulator -= 1f;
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
            embers[i].Vel.Y += 26f * dt;
            embers[i].Vel.X += MathF.Sin(elapsedSeconds * 1.7f + embers[i].Seed) * 22f * dt;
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
        float r = (float)random.NextDouble();
        embers[slot].Active = true;
        embers[slot].Pos = new Vector2(CraterX + (r - 0.5f) * 110f, CraterY - 8f + (float)random.NextDouble() * 24f);
        float vx = ((float)random.NextDouble() - 0.5f) * 260f;
        float vy = -(60f + (float)random.NextDouble() * 190f) * (0.5f + 0.8f * loudAmount);
        embers[slot].Vel = new Vector2(vx, vy);
        embers[slot].Age = 0f;
        embers[slot].Life = 1.8f + (float)random.NextDouble() * 2.6f;
        embers[slot].Size = 0.06f + (float)random.NextDouble() * 0.13f;
        embers[slot].Seed = (float)random.NextDouble() * MathF.Tau;
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(5, 2, 3));
        if (spriteBatch == null || scene == null || glow == null)
            return;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        spriteBatch.End();

        // Crater glow, lava glow and eruption flare.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float pulse = 0.65f + 0.35f * MathF.Sin(elapsedSeconds * 3.1f);
        spriteBatch.Draw(glow, new Vector2(CraterX, CraterY), null, new Color(255, 130, 40) * ((0.25f + 0.50f * loudAmount) * pulse), 0f, new Vector2(128f, 128f), new Vector2(2.6f + loudAmount * 1.4f, 2.2f + loudAmount), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(CraterX, CraterY - 10f), null, new Color(255, 225, 170) * (0.30f + 0.55f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(0.9f + loudAmount * 0.5f, 0.8f + loudAmount * 0.4f), SpriteEffects.None, 0f);
        // Lava river at the bottom.
        float lavaA = 0.12f + 0.34f * lavaLevel + 0.12f * loudAmount;
        spriteBatch.Draw(glow, new Vector2(620f, 690f), null, new Color(255, 95, 25) * lavaA, 0f, new Vector2(128f, 128f), new Vector2(5.2f, 1.4f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(470f, 640f), null, new Color(255, 90, 20) * (lavaA * 0.55f), 0f, new Vector2(128f, 128f), new Vector2(2.2f, 0.6f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(820f, 630f), null, new Color(255, 90, 20) * (lavaA * 0.50f), 0f, new Vector2(128f, 128f), new Vector2(2.0f, 0.55f), SpriteEffects.None, 0f);
        // Ash cloud glow.
        spriteBatch.Draw(glow, new Vector2(CraterX, 150f), null, new Color(200, 60, 25) * (0.12f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(5.5f, 2.0f), SpriteEffects.None, 0f);

        for (int i = 0; i < EmberCount; i++)
        {
            if (!embers[i].Active)
                continue;
            float t = embers[i].Age / embers[i].Life;
            float a = MathF.Sin(t * MathF.PI) * (0.35f + 0.65f * loudAmount);
            Color c = t < 0.45f ? new Color(255, 205, 120) : new Color(255, 110, 35);
            spriteBatch.Draw(glow, embers[i].Pos, null, c * a, 0f, new Vector2(128f, 128f), embers[i].Size * (1f - 0.4f * t), SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        scene?.Dispose();
        glow?.Dispose();
        spriteBatch?.Dispose();
    }
}
