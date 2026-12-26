using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;

namespace M0d1fy
{
    internal sealed class Dial
    {
        private readonly Path progress;
        private readonly Path violet;
        private readonly Path aqua;
        private const double Radius = 159;
        private const double Center = 162;

        internal Dial(Canvas canvas)
        {
            var baseRing = new Ellipse
            {
                Width = 319, Height = 319, Stroke = new SolidColorBrush(Color.FromRgb(51, 50, 64)),
                Fill = Brushes.Black
            };
            Canvas.SetLeft(baseRing, 2.5);
            Canvas.SetTop(baseRing, 2.5);
            canvas.Children.Add(baseRing);
            var small = new SolidColorBrush(Color.FromRgb(61, 61, 72));
            var large = new SolidColorBrush(Color.FromRgb(160, 160, 169));
            for (int i = 0; i < 96; i++)
            {
                bool major = i % 8 == 0;
                double angle = i * Math.PI * 2 / 96;
                Point a = Polar(149, angle);
                Point b = Polar(major ? 138 : 144, angle);
                canvas.Children.Add(new Line
                {
                    X1 = a.X, Y1 = a.Y, X2 = b.X, Y2 = b.Y, Stroke = major ? large : small,
                    StrokeThickness = major ? 1.8 : 1
                });
            }
            violet = MakeArc(canvas, new SolidColorBrush(Storm.Purple));
            aqua = MakeArc(canvas, new SolidColorBrush(Storm.Aqua));
            violet.Data = Arc(130, 40);
            aqua.Data = Arc(-50, 40);
            var gradient = new LinearGradientBrush(Storm.Purple, Storm.Aqua, 40);
            gradient.MappingMode = BrushMappingMode.Absolute;
            gradient.StartPoint = new Point(45, 45);
            gradient.EndPoint = new Point(276, 276);
            progress = MakeArc(canvas, gradient);
        }

        private static Path MakeArc(Canvas canvas, Brush color)
        {
            var arc = new Path
            {
                Stroke = color, StrokeThickness = 3, StrokeStartLineCap = PenLineCap.Round,
                StrokeEndLineCap = PenLineCap.Round
            };
            canvas.Children.Add(arc);
            return arc;
        }

        private static Point Polar(double radius, double angle)
        {
            return new Point(Center + radius * Math.Cos(angle), Center + radius * Math.Sin(angle));
        }

        private static Geometry Arc(double from, double length)
        {
            if (length == 0) return Geometry.Empty;
            if (length >= 360) return new EllipseGeometry(new Point(Center, Center), Radius, Radius);
            var geometry = new StreamGeometry();
            using (var ctx = geometry.Open())
            {
                ctx.BeginFigure(Polar(Radius, from * Math.PI / 180), false, false);
                ctx.ArcTo(Polar(Radius, (from + length) * Math.PI / 180), new Size(Radius, Radius),
                    0, length > 180, SweepDirection.Clockwise, true, false);
            }
            geometry.Freeze();
            return geometry;
        }

        internal void Idle()
        {
            violet.Visibility = aqua.Visibility = Visibility.Visible;
            progress.Visibility = Visibility.Collapsed;
        }

        internal void SetProgress(double amount)
        {
            violet.Visibility = aqua.Visibility = Visibility.Collapsed;
            progress.Visibility = Visibility.Visible;
            progress.Data = Arc(-90, amount * 360);
        }
    }

    internal sealed class Storm
    {
        internal static readonly Color Aqua = Color.FromRgb(91, 242, 246);
        internal static readonly Color Purple = Color.FromRgb(182, 140, 255);

        private readonly Canvas layer;
        private readonly MatrixTransform panelTransform = new MatrixTransform();
        private readonly Grin[] faces;
        private bool moving;

        // Center x, center y, width and initial tilt. Keep the top-right Skip button clear.
        private static readonly int[,] Layout =
        {
            { 85, 98, 176, -18 }, { 766, 335, 207, 16 }, { 255, 409, 151, -10 },
            { 620, 90, 167, 27 }, { 484, 413, 153, 7 }, { 355, 68, 126, 12 },
            { 803, 149, 118, -15 }, { 77, 308, 162, -25 }, { 268, 207, 156, 11 },
            { 613, 262, 161, 10 }, { 435, 238, 244, -9 }
        };

        internal Storm(Grid panel, Canvas stickers)
        {
            layer = stickers;
            panel.RenderTransform = panelTransform;
            Color[] palette = { Aqua, Purple, Color.FromRgb(255, 160, 46), Color.FromRgb(255, 60, 103) };
            faces = new Grin[Layout.GetLength(0)];
            for (int i = 0; i < faces.Length; i++)
            {
                double width = Layout[i, 2];
                var face = new Grin(i == faces.Length - 1 ? Aqua : palette[i % palette.Length])
                {
                    Width = width, Height = width * 0.9, RenderTransformOrigin = new Point(0.5, 0.5),
                    RenderTransform = new MatrixTransform()
                };
                Canvas.SetLeft(face, Layout[i, 0] - width / 2);
                Canvas.SetTop(face, Layout[i, 1] - width * 0.45);
                faces[i] = face;
                layer.Children.Add(face);
            }
        }

        internal void Show(bool motion)
        {
            moving = motion;
            layer.Visibility = Visibility.Visible;
        }

        internal void Hide()
        {
            layer.Visibility = Visibility.Collapsed;
            panelTransform.Matrix = Matrix.Identity;
        }

        private static double Ease(double value)
        {
            double x = Math.Max(0, Math.Min(1, value));
            return x * x * (3 - 2 * x);
        }

        internal void Draw(double time)
        {
            if (moving)
            {
                double first = Ease((time - 0.45) / 1.65);
                double reverse = Ease((time - 2.5) / 2.35);
                double finale = Ease((time - 5.05) / 1.35);
                double turn = first - 2 * reverse + finale;
                double scale = 1 - Ease(time * 2.9) * (0.12 + 0.35 * Math.Abs(Math.Sin(turn * Math.PI)));
                var m = Matrix.Identity;
                m.Scale(scale, scale);
                m.Rotate(360 * turn + 8 * Math.Sin(time * 7) * Ease(time * 3));
                m.Translate(10 * Math.Sin(time * 4), 10 * Math.Sin(time * 6));
                panelTransform.Matrix = m;
            }
            for (int i = 0; i < faces.Length; i++)
            {
                double age = time - i * 0.48;
                bool show = age >= 0 && (moving || i < 4);
                faces[i].Visibility = show ? Visibility.Visible : Visibility.Collapsed;
                if (!show) continue;
                double bounce = moving ? Math.Sin(age * 6) : 0;
                double pop = moving ? Math.Min(age * 4.7, 1) + 0.14 * Math.Sin(age * 12) : 1;
                var m = Matrix.Identity;
                m.Scale(pop, pop);
                m.Rotate(Layout[i, 3] + 11 * bounce);
                m.Translate(0, 10 * bounce);
                ((MatrixTransform)faces[i].RenderTransform).Matrix = m;
            }
        }
    }
}
