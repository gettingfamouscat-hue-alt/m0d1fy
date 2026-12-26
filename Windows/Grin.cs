using System;
using System.Windows;
using System.Windows.Media;

namespace M0d1fy
{
    // The same 160 x 144 drawing space as Grin in App/Effects.swift.
    internal sealed class Grin : FrameworkElement
    {
        private static readonly Geometry Face = Geometry.Parse(
            "M23,75 Q7,63 6,35 Q26,36 35,45 Q44,30 65,25 L55,14 " +
            "Q73,13 82,20 L103,7 L99,25 Q119,27 128,41 Q139,32 154,29 " +
            "Q155,57 138,73 C151,112 110,131 81,136 C41,141 6,110 23,75 Z");
        private static readonly Pen Outline = new Pen(Brushes.Black, 5)
        {
            StartLineCap = PenLineCap.Round,
            EndLineCap = PenLineCap.Round,
            LineJoin = PenLineJoin.Round
        };
        private static readonly Pen Rim = new Pen(Brushes.White, 12) { LineJoin = PenLineJoin.Round };
        private static readonly DrawingGroup Features = DrawFeatures();
        private readonly LinearGradientBrush tint;

        internal Grin(Color accent)
        {
            IsHitTestVisible = false;
            tint = new LinearGradientBrush
            {
                MappingMode = BrushMappingMode.Absolute,
                StartPoint = new Point(42, -14),
                EndPoint = new Point(86, 126),
                GradientStops =
                {
                    new GradientStop(Colors.White, 0),
                    new GradientStop(accent, 0.5),
                    new GradientStop(accent, 1)
                }
            };
            tint.Freeze();
        }

        private static DrawingGroup DrawFeatures()
        {
            var features = new DrawingGroup();
            using (var dc = features.Open())
            {
                var ears = Geometry.Parse("M16,47 L29,51 L24,62 Z M143,43 L131,47 L136,59 Z");
                dc.DrawGeometry(new SolidColorBrush(Color.FromArgb(166, 0, 0, 0)), null, ears);

                var eyes = Geometry.Parse(
                    "M39,54 Q43,83 70,62 Q52,60 39,54 M91,60 Q118,79 121,48 Q108,55 91,60");
                dc.DrawGeometry(Brushes.White, Outline, eyes);
                dc.DrawEllipse(Brushes.Black, null, new Point(59, 63.5), 4, 4.5);
                dc.DrawEllipse(Brushes.Black, null, new Point(102, 60.5), 4, 4.5);
                var brows = Geometry.Parse("M39,43 Q50,42 68,51 M92,48 Q104,37 119,36 M73,72 Q78,66 88,70");
                dc.DrawGeometry(null, Outline, brows);

                var teeth = Geometry.Parse("M32,82 Q86,98 130,72 C119,131 53,136 32,82 Z");
                dc.DrawGeometry(Brushes.White, null, teeth);
                dc.PushClip(teeth);
                var divider = new Pen(Brushes.Black, 2.8);
                dc.DrawGeometry(null, divider, Geometry.Parse("M36,88 Q83,116 126,79"));
                for (int x = 48; x <= 112; x += 16)
                    dc.DrawLine(divider, new Point(x, 76), new Point(x + (80 - x) * 0.29, 120));
                dc.Pop();
                dc.DrawGeometry(null, Outline, teeth);
            }
            features.Freeze();
            return features;
        }

        protected override void OnRender(DrawingContext dc)
        {
            double scale = Math.Min(RenderSize.Width / 160, RenderSize.Height / 144);
            if (scale <= 0) return;
            dc.PushTransform(new MatrixTransform(scale, 0, 0, scale,
                (RenderSize.Width - 160 * scale) / 2, (RenderSize.Height - 144 * scale) / 2));
            dc.DrawGeometry(null, Rim, Face);
            dc.DrawGeometry(tint, Outline, Face);
            dc.DrawDrawing(Features);
            dc.Pop();
        }
    }
}
