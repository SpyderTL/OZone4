using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

interface IVisualization : IDisposable
{
    void LoadContent(GraphicsDevice graphicsDevice);
    void Update(GameTime gameTime, ReadOnlySpan<int> meters);
    void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters);
}
