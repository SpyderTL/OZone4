using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using System.Globalization;

namespace Rpi4Xr18Linux.Visualizations;

// Key 8: ghost train crossing a viaduct at night. Wheels, smoke and light follow loudness.
sealed class GhostTrainVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const float TrainY = 340f;
    const float TrainLength = 900f;
    const int SmokeCount = 60;
    const int StarCount = 90;

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    struct Wheel
    {
        public Vector2 Pos;
        public float Radius;
    }

    sealed class Puff
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
        public float Size;
        public float Phase;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Star[] stars = new Star[StarCount];
    readonly Wheel[] wheels = new Wheel[8];
    int wheelCount;
    readonly Puff[] smoke = new Puff[SmokeCount];
    readonly Random random = new(8181);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? scene;
    Texture2D? loco;
    Texture2D? pixel;
    Vector2 chimney = new(92f, 50f);
    Vector2 headlight = new(44f, 142f);
    Vector2 ghostPos = new(300f, 104f);
    float elapsedSeconds;
    float trainX = 260f;
    float wheelAngle;
    float smokeTimer;
    float nextGhost = 40f;
    float ghostUntil = -1f;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        scene = SceneUtil.Load(graphicsDevice, "train_scene.png");
        loco = SceneUtil.Load(graphicsDevice, "train_loco.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        string path = Path.Combine(AppContext.BaseDirectory, "Assets", "train_meta.txt");
        foreach (string line in File.ReadAllLines(path))
        {
            string[] p = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (p.Length < 3)
                continue;
            if (!float.TryParse(p[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float x) ||
                !float.TryParse(p[2], NumberStyles.Float, CultureInfo.InvariantCulture, out float y))
                continue;
            if (p[0] == "chimney")
                chimney = new Vector2(x, y);
            else if (p[0] == "light")
                headlight = new Vector2(x, y);
            else if (p[0] == "ghost")
                ghostPos = new Vector2(x, y);
            else if (p[0] == "wheel" && p.Length >= 4 && wheelCount < wheels.Length &&
                float.TryParse(p[3], NumberStyles.Float, CultureInfo.InvariantCulture, out float r))
            {
                wheels[wheelCount].Pos = new Vector2(x, y);
                wheels[wheelCount].Radius = r;
                wheelCount++;
            }
        }

        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 8f + (float)random.NextDouble() * 430f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 2f + (float)random.NextDouble() * 4f;
        }
        for (int i = 0; i < SmokeCount; i++)
            smoke[i] = new Puff();
        nextGhost = 40f + (float)random.NextDouble() * 25f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        float speed = 22f + 78f * loudAmount;
        trainX -= speed * dt;
        if (trainX < -TrainLength - 30f)
            trainX = ScreenW + 50f;
        // The train moves left, so the wheel tops move left: turn counter-clockwise on screen.
        wheelAngle -= dt * speed * 0.9f / 28f;

        // Smoke puffs from the chimney, bigger and faster when loud.
        smokeTimer -= dt;
        if (smokeTimer <= 0f)
        {
            smokeTimer = 0.10f + (float)random.NextDouble() * 0.5f / (1f + 2.5f * loudAmount);
            SpawnPuff();
        }
        for (int i = 0; i < SmokeCount; i++)
        {
            Puff p = smoke[i];
            if (!p.Active)
                continue;
            p.Age += dt;
            if (p.Age >= p.Life)
            {
                p.Active = false;
                continue;
            }
            p.Pos.X += p.Vel.X * dt;
            p.Pos.Y += p.Vel.Y * dt;
            p.Vel.X -= 6f * dt;
        }

        // Rare ghost conductor in the cab window.
        if (loud && elapsedSeconds >= nextGhost)
        {
            ghostUntil = elapsedSeconds + 3.6f;
            nextGhost = elapsedSeconds + 50f + (float)random.NextDouble() * 25f;
        }
    }

    void SpawnPuff()
    {
        Puff? p = null;
        for (int i = 0; i < SmokeCount; i++)
        {
            if (!smoke[i].Active)
            {
                p = smoke[i];
                break;
            }
        }
        if (p == null)
            return;
        p.Active = true;
        p.Age = 0f;
        p.Pos = new Vector2(trainX + chimney.X + ((float)random.NextDouble() - 0.5f) * 8f, TrainY + chimney.Y);
        p.Vel = new Vector2(-22f - 26f * loudAmount - (float)random.NextDouble() * 12f, -(30f + 48f * loudAmount + (float)random.NextDouble() * 14f));
        p.Life = 2.2f + (float)random.NextDouble() * 1.1f;
        p.Size = 10f + 12f * loudAmount + (float)random.NextDouble() * 8f;
        p.Phase = (float)random.NextDouble() * MathF.Tau;
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(7, 10, 21));
        if (spriteBatch == null || pixel == null)
            return;

        // Sky glow, stars and moon glow.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 640f), null, new Color(40, 70, 130) * 0.40f, 0f,
            new Vector2(128f, 128f), new Vector2(13f, 5f), SpriteEffects.None, 0f);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.6f + stars[i].Phase * 0.14f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(205, 220, 255) * (0.25f + 0.5f * tw), 0f,
                new Vector2(128f, 128f), stars[i].Size / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.Draw(glow, new Vector2(1080f, 110f), null, new Color(170, 190, 230) * 0.35f, 0f,
            new Vector2(128f, 128f), 2.0f, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Moon, viaduct and train.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(disc, new Vector2(1080f, 110f), null, new Color(225, 228, 215), 0f,
            new Vector2(128f, 128f), 0.34f, SpriteEffects.None, 0f);
        spriteBatch.Draw(scene, Vector2.Zero, Color.White);
        spriteBatch.Draw(loco, new Vector2(trainX, TrainY), Color.White);
        spriteBatch.End();

        // Wheel spokes, headlight, smoke and the ghost.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float spokeA = 0.14f + 0.42f * loudAmount;
        for (int i = 0; i < wheelCount; i++)
        {
            Vector2 c = new(trainX + wheels[i].Pos.X, TrainY + wheels[i].Pos.Y);
            float r = wheels[i].Radius;
            float ang = wheelAngle * (28f / r);
            for (int k = 0; k < 2; k++)
            {
                float a = ang + k * MathF.PI * 0.5f;
                Vector2 d = new(MathF.Cos(a) * r * 0.86f, MathF.Sin(a) * r * 0.86f);
                SceneUtil.DrawLine(spriteBatch, pixel, c - d, c + d, new Color(150, 230, 255) * spokeA, 3f);
            }
        }
        Vector2 light = new(trainX + headlight.X, TrainY + headlight.Y);
        spriteBatch.Draw(glow, light, null, new Color(255, 230, 170) * (0.14f + 0.30f * loudAmount), 0f,
            new Vector2(128f, 128f), new Vector2(4.6f, 2.2f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, light, null, new Color(255, 240, 200) * (0.5f + 0.3f * loudAmount), 0f,
            new Vector2(128f, 128f), 0.35f, SpriteEffects.None, 0f);
        for (int i = 0; i < SmokeCount; i++)
        {
            Puff p = smoke[i];
            if (!p.Active)
                continue;
            float t = p.Age / p.Life;
            float a = MathF.Sin(t * MathF.PI) * (0.16f + 0.16f * loudAmount);
            float size = p.Size + t * 70f + loudAmount * 20f;
            spriteBatch.Draw(glow, p.Pos, null, new Color(120, 128, 148) * a, 0f,
                new Vector2(128f, 128f), size * 2f / 128f, SpriteEffects.None, 0f);
        }
        if (elapsedSeconds < ghostUntil)
        {
            float t = 3.6f - (ghostUntil - elapsedSeconds);
            float env = MathF.Min(1f, t / 0.4f) * MathF.Min(1f, (3.6f - t) / 0.6f);
            env *= 0.85f + 0.15f * MathF.Sin(elapsedSeconds * 13f);
            Vector2 gp = new(trainX + ghostPos.X, TrainY + ghostPos.Y);
            spriteBatch.Draw(glow, gp, null, new Color(170, 235, 255) * (0.75f * env), 0f,
                new Vector2(128f, 128f), new Vector2(0.24f, 0.34f), SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, gp + new Vector2(0f, -12f), null, new Color(220, 250, 255) * (0.9f * env), 0f,
                new Vector2(128f, 128f), 0.13f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        scene?.Dispose();
        loco?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
