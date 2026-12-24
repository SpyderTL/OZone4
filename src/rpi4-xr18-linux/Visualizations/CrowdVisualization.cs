using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key C: crowd silhouettes with raised devil horns, backlit by the stage.
sealed class CrowdVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int HeadCount = 18;

    struct Head
    {
        public int Row;
        public float X;
        public float Y;
        public float Size;
        public float Phase;
        public bool HasArm;
        public float Side;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    static readonly Color Silhouette = new(4, 3, 6);
    readonly Head[] heads = new Head[HeadCount];
    readonly Random random = new(606);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < HeadCount; i++)
        {
            int row = i % 3;
            heads[i].Row = row;
            heads[i].X = 30f + (float)random.NextDouble() * (ScreenW - 60f);
            heads[i].Y = row == 0 ? 648f + (float)random.NextDouble() * 8f :
                row == 1 ? 678f + (float)random.NextDouble() * 8f :
                708f + (float)random.NextDouble() * 8f;
            heads[i].Size = row == 0 ? 42f : row == 1 ? 54f : 66f;
            heads[i].Phase = (float)random.NextDouble() * MathF.Tau;
            heads[i].HasArm = random.NextDouble() < 0.7;
            heads[i].Side = random.NextDouble() < 0.5 ? -1f : 1f;
        }
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
    }

    void DrawDisc(Vector2 pos, float radius, Color color)
    {
        spriteBatch!.Draw(disc!, pos, null, color, 0f, new Vector2(128f, 128f), radius / 128f, SpriteEffects.None, 0f);
    }

    void DrawHead(in Head h)
    {
        float bob = loudAmount * 3f * MathF.Sin(elapsedSeconds * 5f + h.Phase);
        float x = h.X;
        float y = h.Y + bob;
        float size = h.Size;

        if (h.HasArm)
        {
            float pump = loudAmount * (22f + 16f * MathF.Sin(elapsedSeconds * 6.5f + h.Phase)) + 4f * MathF.Sin(elapsedSeconds * 2.1f + h.Phase);
            Vector2 shoulder = new(x + h.Side * size * 0.50f, y + size * 0.45f);
            Vector2 hand = new(x + h.Side * size * 0.62f, y - size * 0.55f - pump);
            Vector2 elbow = new((shoulder.X + hand.X) * 0.5f + h.Side * size * 0.22f, (shoulder.Y + hand.Y) * 0.5f + size * 0.10f);
            SceneUtil.DrawLine(spriteBatch!, pixel!, shoulder, elbow, Silhouette, size * 0.15f);
            SceneUtil.DrawLine(spriteBatch!, pixel!, elbow, hand, Silhouette, size * 0.13f);
            // Devil horns: index and little finger raised.
            SceneUtil.DrawLine(spriteBatch!, pixel!, hand, hand + new Vector2(-size * 0.16f, -size * 0.30f), Silhouette, size * 0.11f);
            SceneUtil.DrawLine(spriteBatch!, pixel!, hand, hand + new Vector2(size * 0.16f, -size * 0.30f), Silhouette, size * 0.11f);
            DrawDisc(hand, size * 0.15f, Silhouette);
        }

        // Shoulders (ellipse) and head.
        spriteBatch!.Draw(disc!, new Vector2(x, y + size * 0.72f), null, Silhouette, 0f, new Vector2(128f, 128f), new Vector2(size * 0.95f / 128f, size * 0.55f / 128f), SpriteEffects.None, 0f);
        DrawDisc(new Vector2(x, y), size * 0.48f, Silhouette);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(8, 4, 12));
        if (spriteBatch == null || glow == null || disc == null || pixel == null)
            return;

        // Stage backlight behind the crowd.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float pulse = 0.30f + 0.45f * loudAmount;
        spriteBatch.Draw(glow, new Vector2(640f, 520f), null, new Color(190, 50, 120) * pulse, 0f, new Vector2(128f, 128f), new Vector2(9f, 3.2f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(220f, 560f), null, new Color(60, 90, 200) * (0.22f + 0.28f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(4f, 2.6f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(1060f, 560f), null, new Color(255, 140, 40) * (0.20f + 0.28f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(4f, 2.6f), SpriteEffects.None, 0f);
        spriteBatch.End();

        // Crowd silhouettes, back rows first.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        for (int row = 0; row < 3; row++)
        {
            for (int i = 0; i < HeadCount; i++)
            {
                if (heads[i].Row == row)
                    DrawHead(in heads[i]);
            }
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
