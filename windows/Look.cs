using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;

namespace Gimbal {
    /// <summary>Colors, letters and the small controls that everything is made of.</summary>
    static partial class Look {
        public static Color Ink = Hex("0E0B0A"), Panel = Hex("181211"), Raised = Hex("221917"), Sand = Hex("F3E9E1"), Muted = Hex("A08F85"), Dot = Hex("4A3A34");
        /// <summary>A thin layer on glass: white on dark, dark on light.</summary>
        public static Color Veil = Colors.White;
        public static bool Light;
        /// <summary>Letters on a red button.</summary>
        public static Color OnHot => Light ? Hex("FFFFFF") : Hex("0E0B0A");
        static ResourceDictionary styles;
        static string dressed = "";

        public static bool SystemLight() {
            try { return (Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1) as int? ?? 1) != 0; } catch { return false; }
        }

        /// <summary>How light a color looks, from 0 to 1.</summary>
        public static double Bright(Color c) => (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) / 255;

        static void Dress(Config c) {
            var own = Hex(c.SkinHex);
            Light = c.Skin == "light" || c.Skin == "system" && SystemLight() || c.Skin == "color" && Bright(own) > 0.55;
            string[] set = Light ? new[] { "FBF6F2", "F3EAE3", "E9DCD2", "2A1D18", "77645A", "D2BFB3" } : new[] { "0E0B0A", "181211", "221917", "F3E9E1", "A08F85", "4A3A34" };
            Ink = Hex(set[0]); Panel = Hex(set[1]); Raised = Hex(set[2]); Sand = Hex(set[3]); Muted = Hex(set[4]); Dot = Hex(set[5]);
            Veil = Light ? Hex("2A1D18") : Colors.White;
            if (c.Skin == "color") {
                Ink = own;
                Panel = Mix(own, Veil, 0.05);
                Raised = Mix(own, Veil, 0.12);
                Muted = Mix(own, Sand, 0.68);
                Dot = Mix(own, Sand, 0.26);
            }
            var app = Application.Current;
            var key = string.Join("", new[] { Ink, Raised, Sand, Muted, Veil });
            if (app == null || styles != null && key == dressed) return;
            dressed = key;
            // The controls have their colors written in their styles, so those are made again with the new ones.
            string Of(Color x) => x.ToString().Substring(3);
            var text = System.Text.RegularExpressions.Regex.Replace(Styles, "#([0-9A-F]{2})FFFFFF", "#${1}" + Of(Veil)).Replace("F3E9E1", Of(Sand)).Replace("A08F85", Of(Muted)).Replace("221917", Of(Raised)).Replace("7A6C64", Of(Muted));
            var made = (ResourceDictionary)XamlReader.Parse(text);
            if (styles != null) app.Resources.MergedDictionaries.Remove(styles);
            app.Resources.MergedDictionaries.Add(made);
            styles = made;
        }
        public static readonly Dictionary<string, (string, string)> Themes = new Dictionary<string, (string, string)> {
            ["ember"] = ("E5402B", "D98A5B"), ["copper"] = ("D98A5B", "9C5535"), ["polar"] = ("7CC4F2", "4668C9"),
            ["lime"] = ("BFE070", "5F9440"), ["violet"] = ("B79BF5", "6A4CC4"), ["graphite"] = ("E4DFD9", "8A847E"),
        };
        public static Color Hot = Hex("E5402B"), Warm = Hex("D98A5B");
        public static readonly FontFamily Icons = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets");
        public static readonly FontFamily Letters = new FontFamily("Segoe UI Variable Display, Segoe UI");

        public static Color Hex(string s) {
            s = (s ?? "").Trim().TrimStart('#');
            return uint.TryParse(s, System.Globalization.NumberStyles.HexNumber, null, out var v) && s.Length == 6
                ? Color.FromRgb((byte)(v >> 16), (byte)(v >> 8), (byte)v) : Color.FromRgb(0xE5, 0x40, 0x2B);
        }

        public static Color Mix(Color a, Color b, double t) {
            t = Math.Min(1, Math.Max(0, t));
            return Color.FromRgb((byte)(a.R + (b.R - a.R) * t), (byte)(a.G + (b.G - a.G) * t), (byte)(a.B + (b.B - a.B) * t));
        }

        public static SolidColorBrush B(Color c, double opacity = 1) {
            var b = new SolidColorBrush(c) { Opacity = opacity };
            b.Freeze();
            return b;
        }

        public static Color Meter(double t) => Mix(Warm, Hot, t);

        public static void Use(Config c) {
            Dress(c);
            var pair = Themes.TryGetValue(c.Theme ?? "", out var p) ? p : (c.CustomHex, null);
            Hot = Hex(pair.Item1);
            Warm = pair.Item2 == null ? Mix(Hot, Dot, 0.45) : Hex(pair.Item2);
            var r = Application.Current?.Resources;
            if (r == null) return;
            r["Hot"] = B(Hot);
            r["Warm"] = B(Warm);
            r["HotSoft"] = B(Hot, 0.22);
        }

        public static void Start(Application app) {
            Use(Store.Now);
        }

        // ---- Pieces

        public static TextBlock Text(string s, double size = 13, bool bold = false, Color? color = null, double opacity = 1) => new TextBlock {
            Text = s, FontSize = size, FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal, Foreground = B(color ?? Sand, opacity),
            FontFamily = Letters, TextTrimming = TextTrimming.CharacterEllipsis,
        };

        public static TextBlock Quiet(string s, double size = 12) {
            var t = Text(s, size, false, Muted);
            t.TextWrapping = TextWrapping.Wrap;
            return t;
        }

        public static TextBlock Glyph(string g, double size = 16, Color? color = null) {
            var t = new TextBlock { Text = g, FontFamily = Icons, FontSize = size, VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
            if (color == null) t.SetResourceReference(TextBlock.ForegroundProperty, "Hot"); else t.Foreground = B(color.Value);
            AutomationProperties.SetName(t, "");
            return t;
        }

        public static T At<T>(T e, double left = 0, double top = 0, double right = 0, double bottom = 0) where T : FrameworkElement {
            e.Margin = new Thickness(left, top, right, bottom);
            return e;
        }

        public static StackPanel Column(double gap, params UIElement[] children) => Stack(Orientation.Vertical, gap, children);
        public static StackPanel Line(double gap, params UIElement[] children) => Stack(Orientation.Horizontal, gap, children);

        static StackPanel Stack(Orientation way, double gap, UIElement[] children) {
            var p = new StackPanel { Orientation = way };
            foreach (var c in children.Where(c => c != null)) {
                if (p.Children.Count > 0 && c is FrameworkElement e)
                    e.Margin = way == Orientation.Vertical ? new Thickness(e.Margin.Left, e.Margin.Top + gap, e.Margin.Right, e.Margin.Bottom) : new Thickness(e.Margin.Left + gap, e.Margin.Top, e.Margin.Right, e.Margin.Bottom);
                p.Children.Add(c);
            }
            return p;
        }

        public static T Middle<T>(this T e) where T : FrameworkElement { e.VerticalAlignment = VerticalAlignment.Center; return e; }

        /// <summary>Something on the left that may shrink, something on the right that keeps its size.</summary>
        public static Grid Ends(UIElement left, UIElement right, double gap = 12) {
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            if (left != null) g.Children.Add(left);
            if (right != null) {
                Grid.SetColumn(right, 1);
                if (right is FrameworkElement e) { e.Margin = new Thickness(gap, 0, 0, 0); e.VerticalAlignment = VerticalAlignment.Center; }
                g.Children.Add(right);
            }
            return g;
        }

        public static Button Push(string text, Action press, bool strong = false, string glyph = null) {
            var line = Line(7);
            if (glyph != null) line.Children.Add(Glyph(glyph, 12, strong ? OnHot : Sand));
            var words = Text(text, 12.5, true, strong ? OnHot : Sand);
            if (glyph != null) words.Margin = new Thickness(7, 0, 0, 0);
            line.Children.Add(words);
            var b = new Button { Content = line, Style = (Style)Application.Current.FindResource(strong ? "Strong" : "Pill") };
            AutomationProperties.SetName(b, text);
            b.Click += (s, e) => press();
            return Lift(b, 1.03);
        }

        public static Button Round(string glyph, string name, Action press, double size = 32, double icon = 14) {
            var b = new Button { Content = Glyph(glyph, icon, Sand), Width = size, Height = size, ToolTip = name, Style = (Style)Application.Current.FindResource("Round") };
            AutomationProperties.SetName(b, name);
            b.Click += (s, e) => { e.Handled = true; press(); };
            return Lift(b, 1.09);
        }

        public static ToggleButton Switch(string name, bool on, Action<bool> set) {
            var t = new ToggleButton { IsChecked = on, Style = (Style)Application.Current.FindResource("Switch") };
            AutomationProperties.SetName(t, name);
            t.Click += (s, e) => {
                var now = t.IsChecked == true;
                set(now);
                // The knob slides across instead of jumping.
                if (Store.Now.Motion && t.Template.FindName("k", t) is FrameworkElement knob) Joints(knob).place.BeginAnimation(TranslateTransform.XProperty, Run(now ? -18 : 18, 0, 0.36, Springy));
            };
            return t;
        }

        /// <summary>A line on a settings page: a name, a few words and a control.</summary>
        public static FrameworkElement Row(string title, string line, UIElement control) {
            var words = Column(2, Text(title, 13.5, true), string.IsNullOrEmpty(line) ? null : Quiet(line));
            words.VerticalAlignment = VerticalAlignment.Center;
            return At(Ends(words, control, 18), 0, 7, 0, 7);
        }

        public static FrameworkElement SwitchRow(string title, string line, bool on, Action<bool> set) => Row(title, line, Switch(title, on, set));

        public static FrameworkElement SliderRow(string title, string line, double value, double low, double high, Func<double, string> say, Action<double> set) {
            var label = Text(say(value), 12.5, true);
            label.Width = 58;
            label.TextAlignment = TextAlignment.Right;
            label.VerticalAlignment = VerticalAlignment.Center;
            var s = new Slider { Minimum = low, Maximum = high, Value = value, Width = 170, SmallChange = (high - low) / 40, LargeChange = (high - low) / 10, IsMoveToPointEnabled = true };
            AutomationProperties.SetName(s, title);
            s.ValueChanged += (o, e) => { label.Text = say(s.Value); set(s.Value); };
            return Row(title, line, Line(4, s, label));
        }

        public static ComboBox Pick(string name, IEnumerable<(string id, string title)> list, string now, Action<string> set, double width = 190) {
            var c = new ComboBox { Width = width };
            AutomationProperties.SetName(c, name);
            foreach (var (id, title) in list) c.Items.Add(new ComboBoxItem { Content = title, Tag = id, IsSelected = id == now });
            c.SelectionChanged += (s, e) => { if (c.SelectedItem is ComboBoxItem i) set((string)i.Tag); };
            return c;
        }

        public static TextBox Field(string name, string value, Action<string> set, double width = 190, string hint = null) {
            var t = new TextBox { Text = value, Width = width, Tag = hint ?? "" };
            AutomationProperties.SetName(t, name);
            t.TextChanged += (s, e) => set(t.Text);
            return t;
        }

        /// <summary>A dark plate with a soft edge, for settings.</summary>
        public static Border Plate(UIElement child, double pad = 18) => new Border {
            Child = child, Padding = new Thickness(pad), CornerRadius = new CornerRadius(16), Background = B(Raised, 0.72), BorderBrush = B(Veil, 0.07), BorderThickness = new Thickness(1),
        };

        /// <summary>Cards beside each other that share the width, as many as fit.</summary>
        public sealed class Tiles : System.Windows.Controls.Primitives.UniformGrid {
            readonly double least;
            public Tiles(double least) { this.least = least; VerticalAlignment = VerticalAlignment.Top; }
            protected override Size MeasureOverride(Size room) {
                if (!double.IsInfinity(room.Width)) Columns = Math.Max(1, (int)(room.Width / least));
                return base.MeasureOverride(room);
            }
        }

        public static FrameworkElement Section(string title, params UIElement[] rows) {
            var head = Text(title, 12, true, Muted);
            return At(Column(8, At(head, 4), Plate(Column(0, rows))), 0, 0, 0, 18);
        }

        public static void Fade(UIElement e, double to, double seconds, Action done = null) {
            if (!Store.Now.Motion) { e.BeginAnimation(UIElement.OpacityProperty, null); e.Opacity = to; done?.Invoke(); return; }
            var a = new DoubleAnimation(to, TimeSpan.FromSeconds(seconds)) { EasingFunction = new QuadraticEase() };
            if (done != null) a.Completed += (s, x) => done();
            e.BeginAnimation(UIElement.OpacityProperty, a);
        }

        const string Styles = @"
<ResourceDictionary xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>
  <Style x:Key='Ring'><Setter Property='Control.Template'><Setter.Value><ControlTemplate><Rectangle Margin='-3' RadiusX='12' RadiusY='12' StrokeThickness='1.5' Stroke='{DynamicResource Hot}'/></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Base' TargetType='Button'>
    <Setter Property='FocusVisualStyle' Value='{StaticResource Ring}'/><Setter Property='Cursor' Value='Hand'/><Setter Property='Foreground' Value='#F3E9E1'/>
    <Setter Property='Padding' Value='14,7'/><Setter Property='HorizontalAlignment' Value='Left'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'>
      <Border x:Name='b' CornerRadius='10' Background='{TemplateBinding Background}' BorderBrush='{TemplateBinding BorderBrush}' BorderThickness='1' Padding='{TemplateBinding Padding}'>
        <ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>
      <ControlTemplate.Triggers>
        <Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='Opacity' Value='0.86'/><Setter TargetName='b' Property='BorderBrush' Value='{DynamicResource Warm}'/></Trigger>
        <Trigger Property='IsPressed' Value='True'><Setter TargetName='b' Property='Opacity' Value='0.65'/></Trigger>
        <Trigger Property='IsEnabled' Value='False'><Setter TargetName='b' Property='Opacity' Value='0.35'/></Trigger>
      </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key='Pill' TargetType='Button' BasedOn='{StaticResource Base}'><Setter Property='Background' Value='#1FFFFFFF'/><Setter Property='BorderBrush' Value='#1AFFFFFF'/></Style>
  <Style x:Key='Strong' TargetType='Button' BasedOn='{StaticResource Base}'><Setter Property='Background' Value='{DynamicResource Hot}'/><Setter Property='BorderBrush' Value='#33FFFFFF'/></Style>
  <Style x:Key='Round' TargetType='Button' BasedOn='{StaticResource Base}'><Setter Property='Padding' Value='0'/><Setter Property='Background' Value='#14FFFFFF'/><Setter Property='BorderBrush' Value='#12FFFFFF'/></Style>
  <Style x:Key='Bare' TargetType='Button' BasedOn='{StaticResource Base}'><Setter Property='Padding' Value='0'/><Setter Property='Background' Value='Transparent'/><Setter Property='BorderBrush' Value='Transparent'/><Setter Property='HorizontalAlignment' Value='Stretch'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'><Border x:Name='b' CornerRadius='10' Background='Transparent' Padding='{TemplateBinding Padding}'><ContentPresenter/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='Background' Value='#14FFFFFF'/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Side' TargetType='Button'>
    <Setter Property='Cursor' Value='Hand'/><Setter Property='FocusVisualStyle' Value='{StaticResource Ring}'/><Setter Property='Margin' Value='0,1'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'><Border CornerRadius='10' Background='{TemplateBinding Background}'><Border x:Name='b' CornerRadius='10' Padding='11,8' Background='Transparent'><ContentPresenter/></Border></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='Background' Value='#12FFFFFF'/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Switch' TargetType='ToggleButton'>
    <Setter Property='Cursor' Value='Hand'/><Setter Property='FocusVisualStyle' Value='{StaticResource Ring}'/><Setter Property='VerticalAlignment' Value='Center'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ToggleButton'>
      <Border x:Name='b' Width='42' Height='24' CornerRadius='12' Background='#24FFFFFF' BorderBrush='#22FFFFFF' BorderThickness='1'>
        <Ellipse x:Name='k' Width='16' Height='16' Fill='#A08F85' HorizontalAlignment='Left' Margin='3,0'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsChecked' Value='True'><Setter TargetName='b' Property='Background' Value='{DynamicResource Hot}'/><Setter TargetName='k' Property='HorizontalAlignment' Value='Right'/><Setter TargetName='k' Property='Fill' Value='#F3E9E1'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Bit' TargetType='RepeatButton'><Setter Property='Focusable' Value='False'/><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='RepeatButton'><Border Background='Transparent'><Border Height='4' CornerRadius='2' Background='{TemplateBinding Background}'/></Border></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='Slider'><Setter Property='FocusVisualStyle' Value='{StaticResource Ring}'/><Setter Property='VerticalAlignment' Value='Center'/><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Slider'>
    <Grid Height='22' Background='Transparent'><Track x:Name='PART_Track'>
      <Track.DecreaseRepeatButton><RepeatButton Command='Slider.DecreaseLarge' Style='{StaticResource Bit}' Background='{DynamicResource Hot}'/></Track.DecreaseRepeatButton>
      <Track.IncreaseRepeatButton><RepeatButton Command='Slider.IncreaseLarge' Style='{StaticResource Bit}' Background='#26FFFFFF'/></Track.IncreaseRepeatButton>
      <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType='Thumb'><Ellipse Width='16' Height='16' Fill='#F3E9E1' Cursor='Hand'/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
    </Track></Grid></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='TextBox'><Setter Property='Foreground' Value='#F3E9E1'/><Setter Property='CaretBrush' Value='{DynamicResource Hot}'/><Setter Property='SelectionBrush' Value='{DynamicResource Hot}'/><Setter Property='FontSize' Value='13'/><Setter Property='VerticalAlignment' Value='Center'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='TextBox'><Border x:Name='b' CornerRadius='9' Background='#33000000' BorderBrush='#22FFFFFF' BorderThickness='1' Padding='9,6'><Grid>
      <TextBlock x:Name='h' Text='{TemplateBinding Tag}' Foreground='#7A6C64' Visibility='Collapsed' IsHitTestVisible='False' Margin='2,0'/><ScrollViewer x:Name='PART_ContentHost'/></Grid></Border>
      <ControlTemplate.Triggers><Trigger Property='Text' Value=''><Setter TargetName='h' Property='Visibility' Value='Visible'/></Trigger><Trigger Property='IsKeyboardFocused' Value='True'><Setter TargetName='b' Property='BorderBrush' Value='{DynamicResource Hot}'/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='ComboBoxItem'><Setter Property='Foreground' Value='#F3E9E1'/><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ComboBoxItem'><Border x:Name='b' CornerRadius='7' Padding='10,6' Background='Transparent'><ContentPresenter/></Border>
    <ControlTemplate.Triggers><Trigger Property='IsHighlighted' Value='True'><Setter TargetName='b' Property='Background' Value='{DynamicResource HotSoft}'/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='ComboBox'><Setter Property='Foreground' Value='#F3E9E1'/><Setter Property='FontSize' Value='13'/><Setter Property='VerticalAlignment' Value='Center'/><Setter Property='FocusVisualStyle' Value='{StaticResource Ring}'/><Setter Property='MaxDropDownHeight' Value='360'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ComboBox'><Grid>
      <ToggleButton Focusable='False' ClickMode='Press' IsChecked='{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}'><ToggleButton.Template><ControlTemplate TargetType='ToggleButton'><Border CornerRadius='9' Background='#1FFFFFFF' BorderBrush='#1AFFFFFF' BorderThickness='1'><TextBlock Text='&#xE70D;' FontFamily='Segoe Fluent Icons, Segoe MDL2 Assets' FontSize='10' Foreground='#A08F85' HorizontalAlignment='Right' VerticalAlignment='Center' Margin='0,0,11,0'/></Border></ControlTemplate></ToggleButton.Template></ToggleButton>
      <ContentPresenter Content='{TemplateBinding SelectionBoxItem}' Margin='12,7,30,7' IsHitTestVisible='False' VerticalAlignment='Center'/>
      <Popup x:Name='PART_Popup' IsOpen='{TemplateBinding IsDropDownOpen}' AllowsTransparency='True' Placement='Bottom' PopupAnimation='Fade' Focusable='False'>
        <Border Background='#F2221917' BorderBrush='#33FFFFFF' BorderThickness='1' CornerRadius='11' Padding='5' Margin='0,5,0,0' MinWidth='{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}' MaxHeight='{TemplateBinding MaxDropDownHeight}'><ScrollViewer><ItemsPresenter/></ScrollViewer></Border></Popup>
    </Grid></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='ScrollBar'><Setter Property='Width' Value='9'/><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ScrollBar'><Track x:Name='PART_Track' IsDirectionReversed='True'><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType='Thumb'><Border CornerRadius='3' Background='#33FFFFFF' Margin='2,1'/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter>
    <Style.Triggers><Trigger Property='Orientation' Value='Horizontal'><Setter Property='Width' Value='Auto'/><Setter Property='Height' Value='0'/></Trigger></Style.Triggers></Style>
  <Style TargetType='ToolTip'><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ToolTip'><Border Background='#F2221917' BorderBrush='#33FFFFFF' BorderThickness='1' CornerRadius='8' Padding='9,5'><ContentPresenter TextElement.Foreground='#F3E9E1' TextElement.FontSize='12'/></Border></ControlTemplate></Setter.Value></Setter></Style>
</ResourceDictionary>";
    }

    /// <summary>The floor of small dots. One tile that repeats, so it costs nothing to keep on the screen.</summary>
    sealed class DotFloor : FrameworkElement {
        static Brush tile;
        public DotFloor() { IsHitTestVisible = false; }
        protected override void OnRender(DrawingContext d) {
            if (tile == null) {
                var g = new GeometryDrawing(Look.B(Look.Dot, 0.55), null, new EllipseGeometry(new Point(8, 8), 0.95, 0.95));
                tile = new DrawingBrush(g) { TileMode = TileMode.Tile, Viewport = new Rect(0, 0, 16, 16), ViewportUnits = BrushMappingMode.Absolute, Viewbox = new Rect(0, 0, 16, 16), ViewboxUnits = BrushMappingMode.Absolute };
                tile.Freeze();
            }
            d.DrawRectangle(tile, null, new Rect(RenderSize));
        }
    }

    /// <summary>A meter made of dots that get warmer.</summary>
    sealed class DotBar : FrameworkElement {
        double value;
        public int Count = 24;
        public double Value { get => value; set { if (Math.Abs(this.value - value) > 0.002) { this.value = value; InvalidateVisual(); } } }
        public DotBar(double v = 0, int count = 24) { value = v; Count = count; Height = 8; }
        protected override void OnRender(DrawingContext d) {
            double gap = ActualWidth / Count, r = Math.Min(3.1, gap * 0.36);
            for (var i = 0; i < Count; i++) {
                var on = value * Count - i;
                var c = on > 0 ? Look.B(Look.Meter((double)i / Count), 0.35 + 0.65 * Math.Min(1, on)) : Look.B(Look.Dot, 0.7);
                d.DrawEllipse(c, null, new Point(gap * (i + 0.5), ActualHeight / 2), r, r);
            }
        }
    }

    /// <summary>The last minutes as columns of dots.</summary>
    sealed class DotGraph : FrameworkElement {
        public IList<double> Values = new double[0];
        public double Top = 1;
        public void Show(IList<double> values, double top) { Values = values; Top = Math.Max(top, 1e-6); InvalidateVisual(); }
        protected override void OnRender(DrawingContext d) {
            int columns = Math.Max(4, (int)(ActualWidth / 7)), rows = Math.Max(3, (int)(ActualHeight / 7));
            double gx = ActualWidth / columns, gy = ActualHeight / rows;
            for (var c = 0; c < columns; c++) {
                var at = Values.Count - columns + c;
                var v = at >= 0 ? Values[at] / Top : 0;
                for (var r = 0; r < rows; r++) {
                    var on = v > (double)r / rows && v > 0.005;
                    d.DrawEllipse(on ? Look.B(Look.Meter((double)r / rows)) : Look.B(Look.Dot, 0.45), null, new Point(gx * (c + 0.5), ActualHeight - gy * (r + 0.5)), 1.9, 1.9);
                }
            }
        }
    }

    /// <summary>Smoked glass with a bright edge. Everything that floats sits in one of these.</summary>
    sealed class Glass : Border {
        public Glass(UIElement child, double round = 22, double pad = 14, double strength = -1) {
            var on = strength < 0 ? Store.Now.Glass : strength;
            CornerRadius = new CornerRadius(round);
            var back = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(0.35, 1) };
            var top = Look.Mix(Look.Mix(Look.Raised, Look.Warm, 0.13), Colors.White, 0.05);
            back.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(255 * on), top.R, top.G, top.B), 0));
            back.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(255 * Math.Min(1, on + 0.05)), Look.Panel.R, Look.Panel.G, Look.Panel.B), 0.55));
            back.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(255 * Math.Min(1, on + 0.08)), Look.Ink.R, Look.Ink.G, Look.Ink.B), 1));
            back.Freeze();
            Background = back;
            var rim = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(1, 1) };
            rim.GradientStops.Add(new GradientStop(Color.FromArgb(120, 255, 244, 236), 0));
            rim.GradientStops.Add(new GradientStop(Color.FromArgb(26, 255, 255, 255), 0.35));
            rim.GradientStops.Add(new GradientStop(Color.FromArgb(18, 255, 255, 255), 0.7));
            rim.GradientStops.Add(new GradientStop(Color.FromArgb(105, Look.Warm.R, Look.Warm.G, Look.Warm.B), 1));
            rim.Freeze();
            BorderBrush = rim;
            BorderThickness = new Thickness(1);
            var g = new Grid();
            if (Store.Now.Dots) g.Children.Add(new DotFloor { Opacity = 0.5, Margin = new Thickness(6), OpacityMask = Mask });
            if (child != null) g.Children.Add(child is FrameworkElement f && pad > 0 ? new Border { Padding = new Thickness(pad), Child = f } : child);
            Child = g;
            SnapsToDevicePixels = true;
        }

        static readonly Brush Mask = MakeMask();
        static Brush MakeMask() {
            var b = new RadialGradientBrush { Center = new Point(1, 1), GradientOrigin = new Point(1, 1), RadiusX = 1.1, RadiusY = 1.1 };
            b.GradientStops.Add(new GradientStop(Colors.Black, 0));
            b.GradientStops.Add(new GradientStop(Colors.Transparent, 1));
            b.Freeze();
            return b;
        }

        /// <summary>The glass with a soft shadow below it. The shadow is kept as a picture of its own, so a clock that ticks on the glass never draws it again.</summary>
        public static Grid Lift(Glass g) {
            var soft = new BlurEffect { Radius = 26, RenderingBias = RenderingBias.Performance };
            soft.Freeze();
            var shape = new Border { CornerRadius = g.CornerRadius, Background = Brushes.Black, Opacity = 0.42, Margin = new Thickness(0, 7, 0, -7), Effect = soft };
            var all = new Grid();
            all.Children.Add(new Border { Child = shape, IsHitTestVisible = false, CacheMode = new BitmapCache() });
            all.Children.Add(g);
            return all;
        }
    }

    /// <summary>A see-through window for things that float: the pad, the notch, the Dock, widgets.</summary>
    class Floating : Window {
        readonly bool through;
        public IntPtr Handle { get; private set; }
        public Floating(bool clickThrough, bool top) {
            through = clickThrough;
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ShowInTaskbar = false;
            ShowActivated = false;
            ResizeMode = ResizeMode.NoResize;
            Topmost = top;
            WindowStartupLocation = WindowStartupLocation.Manual;
            Title = "Gimbal";
            IsHitTestVisible = !clickThrough;
        }

        protected override void OnSourceInitialized(EventArgs e) {
            base.OnSourceInitialized(e);
            Handle = new System.Windows.Interop.WindowInteropHelper(this).Handle;
            Native.Quiet(Handle, through);
        }

        /// <summary>Text can only be typed in a window that may have the focus.</summary>
        public void MayType(bool yes) {
            if (Handle == IntPtr.Zero) return;
            var ex = Native.Style(Handle, -20);
            Native.Style(Handle, -20, yes ? ex & ~0x08000000L : ex | 0x08000000L);
            if (yes) Activate();
        }
    }
}
