using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Media;
using System.Reflection;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

[assembly: AssemblyTitle("m0d1fy")]
[assembly: AssemblyProduct("m0d1fy")]
[assembly: AssemblyDescription("m0d1fy for Windows")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

namespace M0d1fy
{
    internal static class Program
    {
        [STAThread]
        private static void Main()
        {
            var application = new Application();
            application.Run(new DesktopWindow(true));
        }
    }

    internal sealed class DesktopWindow : Window
    {
        private enum Stage { Home, Progress, Panel, Armed, Party, Reveal }
        private Stage stage;
        private readonly Stopwatch clock = new Stopwatch();
        private readonly DispatcherTimer timer = new DispatcherTimer(DispatcherPriority.Render);
        private readonly Grid surface;
        private readonly Grid panel;
        private readonly Button primary;
        private readonly Button skip;
        private readonly List<ToggleButton> switches = new List<ToggleButton>();
        private readonly SoundPlayer sound;
        private readonly bool enableSound;
        private readonly Dial dial;
        private readonly Storm storm;
        private int lastBeat = -1;
        private const double Duration = 6.594;

        private T Get<T>(string name) where T : FrameworkElement
        {
            return (T)surface.FindName(name);
        }

        private static Stream Resource(string name)
        {
            return typeof(DesktopWindow).Assembly.GetManifestResourceStream(name);
        }

        internal DesktopWindow(bool enableSound)
        {
            this.enableSound = enableSound;
            Title = "m0d1fy";
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            ResizeMode = ResizeMode.CanMinimize;
            Background = Brushes.Transparent;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            var area = SystemParameters.WorkArea;
            double scale = Math.Min(1, Math.Min(area.Width * 0.96 / 876, area.Height * 0.96 / 556));
            Width = 876 * scale;
            Height = 556 * scale;

            using (Stream xaml = Resource("Surface.xaml"))
                surface = (Grid)XamlReader.Load(xaml);
            Content = new Viewbox { Child = surface, Stretch = Stretch.Uniform };

            var mark = new BitmapImage();
            using (var png = Resource("Mark.png"))
            {
                mark.BeginInit();
                mark.CacheOption = BitmapCacheOption.OnLoad;
                mark.StreamSource = png;
                mark.EndInit();
                mark.Freeze();
            }
            Icon = mark;
            Get<Image>("SmallLogo").Source = mark;
            Get<Image>("Logo").Source = mark;
            Get<Image>("Logo").Clip = new EllipseGeometry(new Point(120.5, 120.5), 120.5, 120.5);
            Get<Grid>("Face").Children.Add(new Grin(Storm.Aqua));

            sound = new SoundPlayer(Resource("Laugh.wav"));
            sound.Load();

            panel = Get<Grid>("Panel");
            primary = Get<Button>("Primary");
            skip = Get<Button>("Skip");
            dial = new Dial(Get<Canvas>("Dial"));
            storm = new Storm(panel, Get<Canvas>("Stickers"));

            AddSwitches("DesktopItems", "Hide icon labels", "Floating folders", "Live wallpaper", "Compact shortcuts");
            AddSwitches("TaskbarItems", "Transparent bar", "Center icons", "Hide search", "Show seconds");
            AddSwitches("SystemItems", "OLED black mode", "Faster animations", "Neon accent colors", "Custom cursor");

            Get<Grid>("Caption").MouseLeftButtonDown += delegate(object sender, MouseButtonEventArgs e)
            {
                if (e.OriginalSource == sender && e.LeftButton == MouseButtonState.Pressed)
                    DragMove();
            };
            Get<Button>("CloseApp").Click += delegate { Close(); };
            Get<Button>("Minimize").Click += delegate { WindowState = WindowState.Minimized; };
            primary.Click += delegate
            {
                if (stage == Stage.Home) BeginProgress();
                else if (stage == Stage.Progress || stage == Stage.Reveal) Home();
            };
            skip.Click += delegate { Reveal(); };
            Get<Button>("Reset").Click += delegate { Home(); };
            PreviewKeyDown += delegate(object sender, KeyEventArgs e)
            {
                if (e.Key != Key.Escape) return;
                e.Handled = true;
                if (stage == Stage.Party) Reveal();
                else if (stage == Stage.Home) Close();
                else Home();
            };
            StateChanged += delegate
            {
                if (WindowState == WindowState.Minimized && (stage == Stage.Armed || stage == Stage.Party))
                    Reveal();
            };
            Closed += delegate
            {
                timer.Stop();
                StopSound();
                sound.Stream.Dispose();
                sound.Dispose();
            };

            timer.Interval = TimeSpan.FromMilliseconds(16);
            timer.Tick += delegate { Advance(clock.Elapsed.TotalSeconds); };
            Home();
        }

        private void AddSwitches(string group, params string[] names)
        {
            foreach (string name in names)
            {
                var toggle = new ToggleButton { Style = (Style)surface.Resources["Switch"], Content = name };
                toggle.Checked += delegate
                {
                    if (stage == Stage.Panel) SetStage(Stage.Armed);
                };
                switches.Add(toggle);
                Get<StackPanel>(group).Children.Add(toggle);
            }
        }

        // The timer runs only during a transition. Each stage has its own elapsed time.
        private void SetStage(Stage next)
        {
            stage = next;
            timer.Stop();
            clock.Reset();
            if (next == Stage.Progress || next == Stage.Armed || next == Stage.Party)
            {
                clock.Start();
                timer.Start();
            }
        }

        private void SetHero(string status, string heading, string subtitle, string action)
        {
            Get<TextBlock>("Status").Text = status;
            Get<TextBlock>("Heading").Text = heading;
            Get<TextBlock>("Subtitle").Text = subtitle;
            Get<TextBlock>("Action").Text = action;
            AutomationProperties.SetName(primary, action);
            primary.Background = stage == Stage.Progress
                ? new SolidColorBrush(Color.FromRgb(35, 35, 45)) : (Brush)surface.Resources["Ice"];
            primary.Foreground = stage == Stage.Progress ? Brushes.White : Brushes.Black;
            Get<Grid>("Lock").Visibility = stage == Stage.Home ? Visibility.Visible : Visibility.Collapsed;
            Get<Grid>("Instrument").Visibility = stage == Stage.Reveal ? Visibility.Collapsed : Visibility.Visible;
            Get<Grid>("Face").Visibility = stage == Stage.Reveal ? Visibility.Visible : Visibility.Collapsed;
            Get<Grid>("Hero").Visibility = Visibility.Visible;
            panel.Visibility = Visibility.Collapsed;
            skip.Visibility = Visibility.Collapsed;
        }

        private void Home()
        {
            SetStage(Stage.Home);
            StopSound();
            storm.Hide();
            foreach (var toggle in switches) toggle.IsChecked = false;
            dial.Idle();
            SetHero("READY", "m0d1fy", "Windows   ·   No restart", "Jailbreak");
        }

        private void BeginProgress()
        {
            SetStage(Stage.Progress);
            SetHero("IN PROGRESS", "0%", "Checking compatibility", "Cancel");
            dial.SetProgress(0);
        }

        private void OpenPanel()
        {
            SetStage(Stage.Panel);
            Get<Grid>("Hero").Visibility = Visibility.Collapsed;
            panel.Visibility = Visibility.Visible;
            panel.IsEnabled = true;
        }

        private void StartParty()
        {
            SetStage(Stage.Party);
            panel.IsEnabled = false;
            skip.Visibility = Visibility.Visible;
            storm.Show(SystemParameters.ClientAreaAnimation);
            lastBeat = -1;
            Animate(0);
            if (enableSound)
            {
                try { sound.Play(); }
                catch (InvalidOperationException) { /* The visuals can still play without audio. */ }
            }
        }

        private void StopSound()
        {
            if (enableSound) sound.Stop();
        }

        private void Reveal()
        {
            SetStage(Stage.Reveal);
            StopSound();
            storm.Hide();
            SetHero("COMPLETE", "Gotcha!", "That was a prank.\nNothing on your PC changed.", "Play again");
        }

        private static readonly double[] Times = { 0, 0.70, 1.90, 2.35, 3.45, 4.25, 5.45, 6.30 };
        private static readonly double[] Levels = { 0, 15, 32, 47, 53, 75, 92, 100 };

        private static double Percent(double time)
        {
            for (int i = 1; i < Times.Length; i++)
            {
                if (time <= Times[i])
                {
                    double fraction = (time - Times[i - 1]) / (Times[i] - Times[i - 1]);
                    return Levels[i - 1] + fraction * (Levels[i] - Levels[i - 1]);
                }
            }
            return 100;
        }

        private void Advance(double elapsedSeconds)
        {
            switch (stage)
            {
                case Stage.Progress:
                    if (elapsedSeconds >= 6.60)
                    {
                        // Windows goes directly to the local controls.
                        OpenPanel();
                        return;
                    }
                    double progress = Percent(elapsedSeconds);
                    dial.SetProgress(progress / 100);
                    Get<TextBlock>("Heading").Text = ((int)progress) + "%";
                    Get<TextBlock>("Subtitle").Text =
                        progress < 16 ? "Checking compatibility" :
                        progress < 34 ? "Preparing environment" :
                        progress < 57 ? "Loading modules" :
                        progress < 77 ? "Preparing desktop" :
                        progress < 93 ? "Loading customization" : "Finishing up";
                    break;
                case Stage.Armed:
                    if (elapsedSeconds >= 1.35) StartParty();
                    break;
                case Stage.Party:
                    if (elapsedSeconds >= Duration) Reveal();
                    else Animate(elapsedSeconds);
                    break;
            }
        }

        private void Animate(double seconds)
        {
            int beat = (int)(seconds / 0.225) % 8;
            if (beat != lastBeat)
            {
                for (int i = 0; i < switches.Count; i++)
                {
                    switches[i].IsChecked = beat < 4 ? beat % 2 == 0 : (i + beat + i / 3) % 2 == 0;
                }
                lastBeat = beat;
            }
            storm.Draw(seconds);
        }
    }
}
