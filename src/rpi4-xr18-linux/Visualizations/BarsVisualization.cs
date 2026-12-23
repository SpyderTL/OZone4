using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

sealed class BarsVisualization : IVisualization
{
    const int BarLeft = 30;
    const int BarTop = 20;
    const int BarW = 10;
    const int BarPitch = 12;
    const int PlotH = 680;
    const int PlotBottom = 700;

    static readonly Color BackColor = new(0x10, 0x18, 0x20);
    static readonly Color RedColor = new(0xFF, 0x30, 0x20);
    static readonly Color YellowColor = new(0xFF, 0xD0, 0x20);
    static readonly Color GreenColor = new(0x20, 0xD0, 0x40);
    static readonly Color[] WhitePixelData = { Color.White };

    SpriteBatch? spriteBatch;
    Texture2D? pixel;
    Rectangle barRect;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(BackColor);

        spriteBatch!.Begin(SpriteSortMode.Deferred, BlendState.Opaque, SamplerState.PointClamp);
        for (int i = 0; i < 100 && i < meters.Length; i++)
        {
            // height = (raw + 25600) * 680 / 25600, floor -100 dB, top 0 dB.
            int h = (meters[i] + 25600) * PlotH / 25600;
            h = Math.Clamp(h, 0, PlotH);
            if (h == 0)
                continue;

            int x = BarLeft + i * BarPitch;
            int y0 = PlotBottom - h;

            // Red region: rows 20..88.
            DrawRegion(x, y0, BarTop, 88, RedColor);
            // Yellow region: rows 88..190.
            DrawRegion(x, y0, 88, 190, YellowColor);
            // Green region: rows 190..700.
            DrawRegion(x, y0, 190, PlotBottom, GreenColor);
        }
        spriteBatch.End();
    }

    void DrawRegion(int x, int barTop, int regionTop, int regionBottom, Color color)
    {
        int top = Math.Max(barTop, regionTop);
        int bottom = Math.Min(PlotBottom, regionBottom);
        if (bottom <= top)
            return;
        barRect.X = x;
        barRect.Y = top;
        barRect.Width = BarW;
        barRect.Height = bottom - top;
        spriteBatch!.Draw(pixel, barRect, color);
    }

    public void Dispose()
    {
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
