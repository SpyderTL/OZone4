using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key M: heavy metal show. A chrome skull glares under red light, fire jets
// blast up from the stage floor, fog rolls over the crowd and each loud hit
// fires a white strobe flash.
sealed class MetalStageVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int JetCount = 5;
    const int EmberCount = 140;
    const float SkullX = 640f;
    const float SkullY = 250f;

    struct Jet
    {
        public float X;
        public float Height;
    }

    struct Ember
    {
        public Vector2 Pos;
        public float VelX;
        public float VelY;
        public float Life;
        public float MaxLife;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Jet[] jets = new Jet[JetCount];
    readonly Ember[] embers = new Ember[EmberCount];
    readonly Random random = new(6660);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? glow;
    Texture2D? pixel;
    int nextEmber;
    float elapsedSeconds;
    bool loud;
    float loudAmount;
    float flash;
    float pulse;
    float shake;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "metal_stage.jpg");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < JetCount; i++)
        {
            jets[i].X = 150f + i * 245f + ((float)random.NextDouble() * 40f - 20f);
            jets[i].Height = 0.55f + (float)random.NextDouble() * 0.45f;
        }
        for (int i = 0; i < EmberCount; i++)
        {
            embers[i].MaxLife = 0f;
            embers[i].Pos = new Vector2(-100f, -100f);
        }
    }

    void SpawnEmber(ref Ember e)
    {
        int jet = random.Next(JetCount);
        float hot = 0.55f + 0.45f * loudAmount;
        e.Pos = new Vector2(jets[jet].X + ((float)random.NextDouble() * 90f - 45f), ScreenH - 20f);
        e.VelX = ((float)random.NextDouble() * 2f - 1f) * 70f;
        e.VelY = -(160f + (float)random.NextDouble() * 260f) * jets[jet].Height * hot;
        e.MaxLife = 0.5f + (float)random.NextDouble() * 1.1f;
        e.Life = e.MaxLife;
        e.Size = 0.05f + (float)random.NextDouble() * 0.11f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        bool wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        pulse += (loudAmount - pulse) * MathF.Min(1f, dt * 7f);

        if (loud && !wasLoud)
            flash = 1f;
        flash = MathF.Max(0f, flash - dt * 5.5f);
        shake = 3f + 4f * pulse;

        // Embers rise from the fire jets. More spawn when loud.
        int spawn = loud ? 4 : 1;
        for (int s = 0; s < spawn; s++)
        {
            int idx = nextEmber;
            nextEmber = (nextEmber + 1) % EmberCount;
            SpawnEmber(ref embers[idx]);
        }
        for (int i = 0; i < EmberCount; i++)
        {
            Ember e = embers[i];
            if (e.Life <= 0f)
                continue;
            e.Life -= dt;
            e.Pos.X += (e.VelX + MathF.Sin(elapsedSeconds * 3f + i) * 40f) * dt;
            e.Pos.Y += e.VelY * dt;
            e.VelY -= 30f * dt;
            embers[i] = e;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(10, 3, 3));
        if (spriteBatch == null || scene == null || glow == null || pixel == null)
            return;

        float ox = MathF.Sin(elapsedSeconds * 53f) * shake;
        float oy = MathF.Cos(elapsedSeconds * 41f) * shake * 0.6f;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, new Rectangle(-8, -8, ScreenW + 16, ScreenH + 16), Color.White);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        // Chrome skull red glare.
        spriteBatch.Draw(glow, new Vector2(SkullX, SkullY), null, new Color(255, 40, 30) * (0.14f + 0.34f * pulse), 0f, new Vector2(128f, 128f), new Vector2(4.6f, 3.4f), SpriteEffects.None, 0f);
        // Two red eye points.
        spriteBatch.Draw(glow, new Vector2(SkullX - 62f, SkullY - 6f) + new Vector2(ox, oy), null, new Color(255, 80, 60) * (0.45f + 0.55f * pulse), 0f, new Vector2(128f, 128f), 0.55f + 0.35f * pulse, SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(SkullX + 62f, SkullY - 6f) + new Vector2(ox, oy), null, new Color(255, 80, 60) * (0.45f + 0.55f * pulse), 0f, new Vector2(128f, 128f), 0.55f + 0.35f * pulse, SpriteEffects.None, 0f);

        // Stage fog.
        spriteBatch.Draw(glow, new Vector2(640f, 690f), null, new Color(150, 140, 160) * (0.14f + 0.14f * pulse), 0f, new Vector2(128f, 128f), new Vector2(13f, 2.2f), SpriteEffects.None, 0f);

        // Fire jets from the floor.
        for (int i = 0; i < JetCount; i++)
        {
            float flick = 0.8f + 0.2f * MathF.Sin(elapsedSeconds * 22f + i * 1.9f);
            float h = jets[i].Height * (0.45f + 0.55f * loudAmount) * flick;
            float x = jets[i].X;
            spriteBatch.Draw(glow, new Vector2(x, ScreenH - 10f), null, new Color(255, 120, 30) * (0.35f + 0.35f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(0.9f, 0.5f + 1.3f * h), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, new Vector2(x, ScreenH - 10f - 90f * h), null, new Color(255, 190, 70) * (0.30f + 0.40f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(0.55f, 0.9f * h + 0.3f), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, new Vector2(x, ScreenH - 10f - 40f * h), null, new Color(255, 240, 200) * (0.22f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(0.28f, 0.5f * h + 0.2f), SpriteEffects.None, 0f);
        }

        // Embers.
        for (int i = 0; i < EmberCount; i++)
        {
            Ember e = embers[i];
            if (e.Life <= 0f)
                continue;
            float u = e.Life / e.MaxLife;
            float a = u * u;
            Color c = new Color(255, (int)(120f + 110f * u), 40);
            spriteBatch.Draw(glow, e.Pos, null, c * a, 0f, new Vector2(128f, 128f), e.Size, SpriteEffects.None, 0f);
        }

        // Strobe flash on each loud hit.
        if (flash > 0f)
        {
            spriteBatch.Draw(glow, new Vector2(640f, 360f), null, new Color(255, 240, 240) * (0.35f * flash), 0f, new Vector2(128f, 128f), new Vector2(14f, 8f), SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        if (flash > 0f)
        {
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied);
            byte a = (byte)(Math.Clamp(flash * 0.20f, 0f, 1f) * 255f);
            spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, ScreenH), new Color((byte)255, (byte)245, (byte)235, a));
            spriteBatch.End();
        }
    }

    public void Dispose()
    {
        scene?.Dispose();
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
