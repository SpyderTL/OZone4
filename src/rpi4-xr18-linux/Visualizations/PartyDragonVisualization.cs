using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key G: a party of adventurers, seen from behind, face a dragon head coming
// out of the darkness with fire and smoke pouring from its mouth.
// The dragon breath and the party are image assets. The image does not move;
// it glows brighter with the music, and the party casts a moving shadow.
sealed class PartyDragonVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int StarCount = 70;
    const int EmberCount = 140;
    const float MouthX = 640f;
    const float MouthY = 395f;
    // Party image placement: feet at the bottom edge of the image.
    const float PartyScale = 0.48f;
    const float PartyFeetY = 676f;

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    struct Ember
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
        public float Phase;
        public float Flutter;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Star[] stars = new Star[StarCount];
    readonly Ember[] embers = new Ember[EmberCount];
    readonly Random random = new(2020);
    readonly VertexPositionColorTexture[] shadowVerts = new VertexPositionColorTexture[6];
    SpriteBatch? spriteBatch;
    BasicEffect? shadowEffect;
    Texture2D? glow;
    Texture2D? pixel;
    Texture2D? dragonBreath;
    Texture2D? party;
    float elapsedSeconds;
    float emberAccumulator;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        dragonBreath = SceneUtil.Load(graphicsDevice, "dragon_breath.png");
        party = SceneUtil.Load(graphicsDevice, "party.png");
        shadowEffect = new BasicEffect(graphicsDevice)
        {
            TextureEnabled = true,
            Texture = party,
            VertexColorEnabled = true,
            LightingEnabled = false,
            World = Matrix.Identity,
            View = Matrix.Identity,
            Projection = Matrix.CreateOrthographicOffCenter(0f, ScreenW, 720f, 0f, 0f, 1f),
        };
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 8f + (float)random.NextDouble() * 290f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 0.045f + (float)random.NextDouble() * 0.05f;
        }
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        // Slow fade for the dragon glow: 8 s in and 4 s out.
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount, 8f, 4f);

        // Glowing embers fly up from the fire, flutter, and leave the screen.
        emberAccumulator += dt * (8f + 40f * loudAmount);
        while (emberAccumulator >= 1f)
        {
            emberAccumulator -= 1f;
            SpawnEmber();
        }
        for (int i = 0; i < EmberCount; i++)
        {
            if (!embers[i].Active)
                continue;
            Ember e = embers[i];
            e.Age += dt;
            e.Pos.X += (e.Vel.X + MathF.Sin(e.Age * 0.6f + e.Phase) * e.Flutter) * dt;
            e.Pos.Y += (e.Vel.Y + MathF.Sin(e.Age * 0.8f + e.Phase * 2.1f) * e.Flutter * 0.25f) * dt;
            if (e.Age >= e.Life || e.Pos.Y < -40f || e.Pos.X < -40f || e.Pos.X > ScreenW + 40f)
                e.Active = false;
            embers[i] = e;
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
        float spread = (float)random.NextDouble() - 0.5f;
        Ember e = new Ember();
        e.Active = true;
        e.Pos = new Vector2(MouthX + spread * (120f + 220f * (float)random.NextDouble()), 420f + (float)random.NextDouble() * 250f);
        e.Vel = new Vector2(((float)random.NextDouble() - 0.5f) * 90f, -(8f + (float)random.NextDouble() * 12f) * (0.7f + 0.5f * loudAmount));
        e.Age = 0f;
        e.Life = 7f + (float)random.NextDouble() * 5f;
        e.Phase = (float)random.NextDouble() * MathF.Tau;
        e.Flutter = 4f + (float)random.NextDouble() * 5f;
        e.Size = 0.045f + (float)random.NextDouble() * 0.085f;
        embers[slot] = e;
    }

    // ---------- backdrop ----------

    void Strip(int x, float top, float bottom, Color color)
    {
        int y0 = (int)top;
        int h = (int)(bottom - top);
        if (h > 0)
            spriteBatch!.Draw(pixel!, new Rectangle(x, y0, 10, h), color);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(4, 5, 9));
        if (spriteBatch == null || glow == null || pixel == null || dragonBreath == null || party == null)
            return;

        float glowLevel = 0.15f + 0.85f * loudAmount;

        // Stars.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.5f + stars[i].Phase * 0.12f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(190, 200, 240) * (0.10f + 0.18f * tw), 0f, new Vector2(128f, 128f), stars[i].Size, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Dragon head image over pure black, glowing with the music.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        float pulse = 0.06f + 0.94f * loudAmount + 0.035f * MathF.Sin(elapsedSeconds * 9.3f) * loudAmount;
        spriteBatch.Draw(dragonBreath, Vector2.Zero, null, Color.White * pulse, 0f, Vector2.Zero, 1f, SpriteEffects.None, 0f);

        // Extra glow at the mouth on loud notes.
        float mouthGlow = 0.012f + 0.30f * loudAmount;
        spriteBatch.Draw(glow, new Vector2(MouthX, MouthY + 40f), null, new Color(255, 120, 40) * mouthGlow, 0f, new Vector2(128f, 128f), new Vector2(2.6f, 2.0f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(MouthX, MouthY + 20f), null, new Color(255, 220, 160) * (mouthGlow * 0.8f), 0f, new Vector2(128f, 128f), 0.9f, SpriteEffects.None, 0f);

        // Glowing embers.
        for (int i = 0; i < EmberCount; i++)
        {
            Ember e = embers[i];
            if (!e.Active)
                continue;
            float t = e.Age / e.Life;
            float a = MathF.Pow(MathF.Sin(MathF.Min(t, 1f) * MathF.PI), 0.6f) * (0.06f + 0.94f * loudAmount);
            float tw = 0.75f + 0.25f * MathF.Sin(e.Age * 13f + e.Phase);
            spriteBatch.Draw(glow, e.Pos, null, new Color(255, 120, 40) * (a * 0.55f * tw), 0f, new Vector2(128f, 128f), e.Size * 1.7f, SpriteEffects.None, 0f);
            spriteBatch.Draw(glow, e.Pos, null, new Color(255, 225, 160) * (a * 0.95f * tw), 0f, new Vector2(128f, 128f), e.Size * 0.7f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Animated shadow of the party behind them, swaying and flickering with the fire.
        // Shadow falls down toward the camera. The top stays fixed at the feet
        // line. Only the bottom moves, slowly.
        float shadowAlpha = (0.40f + 0.18f * loudAmount) * (0.96f + 0.04f * MathF.Sin(elapsedSeconds * 1.6f));
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        Vector2 partyOrigin = new(party.Width * 0.5f, party.Height);
        spriteBatch.Draw(party, new Vector2(640f, PartyFeetY), null, Color.White, 0f, partyOrigin, PartyScale, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Shadow quad: top edge fixed at the feet line, bottom edge moves slowly
        // left and right. The top is wider than the bottom, so the quad tapers.
        DrawShadowQuad(shadowAlpha);
    }

    void DrawShadowQuad(float shadowAlpha)
    {
        if (shadowEffect == null || party == null)
            return;
        float topY = PartyFeetY - 10f;
        float bottomY = 860f;
        float bottomShift = 4.5f * MathF.Sin(elapsedSeconds * 11.5f) + 2f * MathF.Sin(elapsedSeconds * 18f + 1f);
        float topW = party.Width * PartyScale * 1.0f;
        float bottomW = topW - 20f;
        Color c = new Color(255, 255, 255) * shadowAlpha;
        // Texture V=1 is the feet, so it goes on the top edge of the quad.
        Vector3 tl = new(640f - topW * 0.5f, topY, 0f);
        Vector3 tr = new(640f + topW * 0.5f, topY, 0f);
        Vector3 bl = new(640f + bottomShift - bottomW * 0.5f, bottomY, 0f);
        Vector3 br = new(640f + bottomShift + bottomW * 0.5f, bottomY, 0f);
        shadowVerts[0] = new VertexPositionColorTexture(tl, c, new Vector2(0f, 1f));
        shadowVerts[1] = new VertexPositionColorTexture(tr, c, new Vector2(1f, 1f));
        shadowVerts[2] = new VertexPositionColorTexture(bl, c, new Vector2(0f, 0f));
        shadowVerts[3] = new VertexPositionColorTexture(tr, c, new Vector2(1f, 1f));
        shadowVerts[4] = new VertexPositionColorTexture(br, c, new Vector2(1f, 0f));
        shadowVerts[5] = new VertexPositionColorTexture(bl, c, new Vector2(0f, 0f));
        GraphicsDevice gd = spriteBatch!.GraphicsDevice;
        gd.BlendState = BlendState.AlphaBlend;
        gd.DepthStencilState = DepthStencilState.None;
        gd.RasterizerState = RasterizerState.CullNone;
        foreach (EffectPass pass in shadowEffect.CurrentTechnique.Passes)
        {
            pass.Apply();
            gd.DrawUserPrimitives(PrimitiveType.TriangleList, shadowVerts, 0, 2);
        }
    }

    public void Dispose()
    {
        glow?.Dispose();
        pixel?.Dispose();
        dragonBreath?.Dispose();
        party?.Dispose();
        shadowEffect?.Dispose();
        spriteBatch?.Dispose();
    }
}
