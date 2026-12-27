# GuidedAI's own window: what is connected, what happened, and two choices. helper.ps1 loads this.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
if (-not ('GuidedShell' -as [type])) {
    Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public class GuidedShell {
    [DllImport("shell32.dll")] static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int what, ref int value, int size);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
    // Its own place in the taskbar instead of PowerShell's.
    public static void Own() { try { SetCurrentProcessExplicitAppUserModelID("Guided.GuidedAI"); } catch { } }
    public static void Round(IntPtr h) { int v = 2; try { DwmSetWindowAttribute(h, 33, ref v, 4); } catch { } }
    public static void Console(bool show) { IntPtr h = GetConsoleWindow(); if (h != IntPtr.Zero) ShowWindow(h, show ? 5 : 0); }
}
'@
}

# A shortcut that opens GuidedAI without a console window. -Quiet: minimized.
function New-GuidedLink($file, [switch]$Quiet) {
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut($file)
    $s.TargetPath = Join-Path $env:SystemRoot 'System32\conhost.exe'
    $s.Arguments = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $PSScriptRoot 'helper.ps1') + '"' + $(if ($Quiet) { ' -Quiet' })
    $s.WorkingDirectory = $PSScriptRoot; $s.IconLocation = Join-Path $PSScriptRoot 'GuidedAI.ico'; $s.WindowStyle = 7
    $s.Description = 'GuidedAI, the chat helper for Guided'
    $s.Save()
}
# Starting with Windows is one shortcut in your Startup folder, and nothing else.
function Test-GuidedStartup($folder) { Test-Path -LiteralPath (Join-Path $folder 'GuidedAI.lnk') }
function Set-GuidedStartup($folder, $on) {
    $file = Join-Path $folder 'GuidedAI.lnk'
    if ($on) { New-GuidedLink $file -Quiet } elseif (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
}

$GuidedColor = @{ bg = '#111318'; surface = '#1A1D24'; border = '#303641'; text = '#F1F3F7'; soft = '#A4ACBA'; muted = '#717A89'; accent = '#69A7FF'; success = '#42C993'; warning = '#F2B85A' }
function GuidedBrush($name) { [Windows.Media.BrushConverter]::new().ConvertFromString($GuidedColor[$name]) }

# $on: startup and tray are called with $true or $false, asked once the first question is answered.
function New-GuidedWindow($on, [bool]$startup, [bool]$tray, [bool]$ask) {
    [xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="GuidedAI" Width="400" Height="612" WindowStyle="None" ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen" Background="#111318"
  Foreground="#F1F3F7" FontSize="13" UseLayoutRounding="True" TextOptions.TextFormattingMode="Display">
 <WindowChrome.WindowChrome><WindowChrome CaptionHeight="52" CornerRadius="0" GlassFrameThickness="0,0,0,1" ResizeBorderThickness="0" UseAeroCaptionButtons="False"/></WindowChrome.WindowChrome>
 <Window.Resources>
  <Style x:Key="Card" TargetType="Border"><Setter Property="Background" Value="#1A1D24"/><Setter Property="BorderBrush" Value="#303641"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="8"/><Setter Property="Padding" Value="14,12"/><Setter Property="Margin" Value="0,0,0,10"/></Style>
  <Style x:Key="Small" TargetType="TextBlock"><Setter Property="FontSize" Value="12"/><Setter Property="Foreground" Value="#A4ACBA"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
  <Style x:Key="Head" TargetType="TextBlock"><Setter Property="FontSize" Value="11"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Foreground" Value="#717A89"/></Style>
  <Style TargetType="Button">
   <Setter Property="Foreground" Value="#F1F3F7"/><Setter Property="Background" Value="#242832"/><Setter Property="BorderBrush" Value="#303641"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Padding" Value="14,7"/><Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
    <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
    <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#69A7FF"/></Trigger></ControlTemplate.Triggers>
   </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Bare" TargetType="Button">
   <Setter Property="Width" Value="32"/><Setter Property="Height" Value="28"/><Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
    <Border x:Name="b" Background="Transparent" CornerRadius="6"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
    <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2D323E"/></Trigger></ControlTemplate.Triggers>
   </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="CheckBox">
   <Setter Property="Foreground" Value="#F1F3F7"/>   <Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
    <Grid Background="Transparent"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
     <ContentPresenter VerticalAlignment="Center"/>
     <Border x:Name="t" Grid.Column="1" Width="36" Height="20" CornerRadius="10" Background="#242832" BorderBrush="#303641" BorderThickness="1" VerticalAlignment="Center" Margin="12,0,0,0"><Ellipse x:Name="k" Width="12" Height="12" Fill="#717A89" HorizontalAlignment="Left" Margin="3,0"/></Border>
    </Grid>
    <ControlTemplate.Triggers>
     <Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="#69A7FF"/><Setter TargetName="t" Property="BorderBrush" Value="#69A7FF"/><Setter TargetName="k" Property="Fill" Value="#111318"/><Setter TargetName="k" Property="HorizontalAlignment" Value="Right"/></Trigger>
     <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="t" Property="BorderBrush" Value="#F1F3F7"/></Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="ScrollBar"><Setter Property="Width" Value="6"/><Setter Property="MinWidth" Value="6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
   <Track x:Name="PART_Track" IsDirectionReversed="True"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#303641" CornerRadius="3"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track>
  </ControlTemplate></Setter.Value></Setter></Style>
 </Window.Resources>
 <Border Background="#111318" BorderBrush="#303641" BorderThickness="1"><DockPanel>
  <Grid DockPanel.Dock="Top" Height="52" Margin="14,0,10,0">
   <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="Gnome" Width="28" Height="28" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="GuidedAI" FontSize="16" FontWeight="Bold" Margin="10,0,0,0" VerticalAlignment="Center"/></StackPanel>
   <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
    <Button x:Name="Min" Style="{StaticResource Bare}" ToolTip="Minimize"><Rectangle Width="11" Height="1.5" Fill="#A4ACBA"/></Button>
    <Button x:Name="Quit" Style="{StaticResource Bare}" ToolTip="Stop GuidedAI"><Path Data="M0,0 L10,10 M10,0 L0,10" Stroke="#A4ACBA" StrokeThickness="1.5"/></Button>
   </StackPanel>
  </Grid>
  <Grid Margin="14,0,14,4"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
   <Border Style="{StaticResource Card}"><StackPanel>
    <DockPanel><Ellipse x:Name="Dot" Width="10" Height="10" Fill="#717A89" Margin="0,1,10,0" VerticalAlignment="Center"/><TextBlock x:Name="Status" Text="Starting" FontSize="15" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
    <TextBlock x:Name="Note" Style="{StaticResource Small}" Margin="20,3,0,0"/>
    <Border Height="1" Background="#303641" Margin="0,11,0,10"/>
    <Grid><TextBlock Text="Claude" Style="{StaticResource Small}"/><TextBlock x:Name="Claude" FontSize="12" FontWeight="SemiBold" HorizontalAlignment="Right"/></Grid>
    <Grid Margin="0,6,0,0"><TextBlock Text="GPT" Style="{StaticResource Small}"/><TextBlock x:Name="Gpt" FontSize="12" FontWeight="SemiBold" HorizontalAlignment="Right"/></Grid>
    <DockPanel x:Name="SetupRow" Margin="0,11,0,0" Visibility="Collapsed"><Button x:Name="Setup" DockPanel.Dock="Right" Content="Set up Claude" Margin="12,0,0,0" VerticalAlignment="Center" Background="#69A7FF" BorderBrush="#69A7FF" Foreground="#111318"/><TextBlock x:Name="SetupNote" Style="{StaticResource Small}" VerticalAlignment="Center"/></DockPanel>
   </StackPanel></Border>
   <Border x:Name="Question" Grid.Row="1" Style="{StaticResource Card}" BorderBrush="#69A7FF"><StackPanel>
    <TextBlock Text="Start with Windows?" FontWeight="SemiBold"/>
    <TextBlock Style="{StaticResource Small}" Margin="0,3,0,10" Text="GuidedAI opens minimized and waits for WoW, so it's always ready."/>
    <StackPanel Orientation="Horizontal"><Button x:Name="Yes" Content="Yes, start it" Background="#69A7FF" BorderBrush="#69A7FF" Foreground="#111318"/><Button x:Name="No" Content="No thanks" Margin="8,0,0,0"/></StackPanel>
   </StackPanel></Border>
   <Border Grid.Row="2" Style="{StaticResource Card}" Padding="14,12,6,8"><DockPanel>
    <TextBlock DockPanel.Dock="Top" Text="ACTIVITY" Style="{StaticResource Head}" Margin="0,0,0,8"/>
    <ScrollViewer x:Name="Scroll" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="Log" Margin="0,0,8,0"/></ScrollViewer>
   </DockPanel></Border>
   <Border Grid.Row="3" Style="{StaticResource Card}"><StackPanel>
    <CheckBox x:Name="Startup"><StackPanel><TextBlock Text="Start with Windows"/><TextBlock Style="{StaticResource Small}" Text="Opens minimized and waits for WoW."/></StackPanel></CheckBox>
    <CheckBox x:Name="Tray" Margin="0,11,0,0"><StackPanel><TextBlock Text="Minimize to the tray"/><TextBlock Style="{StaticResource Small}" Text="Click the gnome by the clock to reopen it."/></StackPanel></CheckBox>
    <Border Height="1" Background="#303641" Margin="0,11,0,10"/>
    <DockPanel><Button x:Name="Update" DockPanel.Dock="Right" Content="Update" Margin="12,0,0,0" VerticalAlignment="Center"/><StackPanel VerticalAlignment="Center"><TextBlock x:Name="Version" Text="Guided"/><TextBlock x:Name="UpdateNote" Style="{StaticResource Small}" Text="Updates the addon and this app."/></StackPanel></DockPanel>
   </StackPanel></Border>
  </Grid>
 </DockPanel></Border>
</Window>
'@
    $w = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
    $ui = @{ window = $w; on = $on; busy = $false; spot = $null; news = '' }
    foreach ($n in 'Gnome', 'Min', 'Quit', 'Dot', 'Status', 'Note', 'Claude', 'Gpt', 'Question', 'Yes', 'No', 'Scroll', 'Log', 'Startup', 'Tray', 'Update', 'Version', 'UpdateNote', 'SetupRow', 'Setup', 'SetupNote') { $ui[$n] = $w.FindName($n) }
    $fonts = Join-Path (Split-Path $PSScriptRoot) 'Media\Fonts'
    if (Test-Path $fonts) { $w.FontFamily = New-Object Windows.Media.FontFamily ([Uri]($fonts + '\')), './#Inter, Segoe UI' }
    $ico = Join-Path $PSScriptRoot 'GuidedAI.ico'
    $frames = [Windows.Media.Imaging.BitmapDecoder]::Create([Uri]$ico, 'None', 'OnLoad').Frames
    $w.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$ico, 'None', 'OnLoad')
    $ui.Gnome.Source = $frames | Sort-Object PixelWidth | Select-Object -Last 1
    $ui.Startup.IsChecked = $startup; $ui.Tray.IsChecked = $tray
    $ui.Question.Visibility = if ($ask -and -not $startup) { 'Visible' } else { 'Collapsed' }
    # Every handler finds the window's parts through Tag, so nothing hangs on names elsewhere.
    foreach ($n in 'Min', 'Quit', 'Yes', 'No', 'Startup', 'Tray', 'Update', 'Setup') { $ui[$n].Tag = $ui }
    $w.Tag = $ui
    $ui.Min.Add_Click({ $this.Tag.window.WindowState = 'Minimized' })
    $ui.Quit.Add_Click({ $this.Tag.window.Close() })
    $ui.Update.Add_Click({ & $this.Tag.on.update })
    $ui.Setup.Add_Click({ & $this.Tag.on.setup })
    $ui.Yes.Add_Click({ $this.Tag.Startup.IsChecked = $true; $this.Tag.Question.Visibility = 'Collapsed'; & $this.Tag.on.asked })
    $ui.No.Add_Click({ $this.Tag.Question.Visibility = 'Collapsed'; & $this.Tag.on.asked })
    $changed = {
        $u = $this.Tag
        if ($u.busy) { return }
        try { & $u.on[$this.Name.ToLower()] ([bool]$this.IsChecked) }
        catch { $u.busy = $true; $this.IsChecked = -not $this.IsChecked; $u.busy = $false; Add-GuidedLine $u "That couldn't be changed: $($_.Exception.Message)" 'warning' }
    }
    # Switching it on also does it, so it's clear where the window goes.
    foreach ($n in 'Startup', 'Tray') { $ui[$n].Add_Checked($changed); $ui[$n].Add_Unchecked($changed) }
    $ui.Tray.Add_Checked({ if ($this.IsChecked -and $this.Tag.window.IsVisible) { Hide-GuidedWindow $this.Tag } })
    $w.Add_SourceInitialized({ [GuidedShell]::Round((New-Object Windows.Interop.WindowInteropHelper $this).Handle) })
    $w.Add_StateChanged({ if ($this.WindowState -eq 'Minimized' -and $this.Tag.Tray.IsChecked) { Hide-GuidedWindow $this.Tag } })
    $w.Add_Closed({ if ($this.Tag.spot) { $this.Tag.spot.Visible = $false; $this.Tag.spot.Dispose(); $this.Tag.spot = $null }; $this.Dispatcher.InvokeShutdown() })
    return $ui
}
# Into the tray, by the clock. A click brings it back.
function Hide-GuidedWindow($ui) {
    if (-not $ui.spot) {
        $t = New-Object Windows.Forms.NotifyIcon
        $t.Icon = New-Object Drawing.Icon (Join-Path $PSScriptRoot 'GuidedAI.ico'), 16, 16; $t.Text = if ($ui.news) { "GuidedAI: $($ui.news)" } else { 'GuidedAI' }
        $menu = New-Object Windows.Forms.ContextMenuStrip
        $menu.Items.Add('Open GuidedAI').Tag = $ui; $menu.Items.Add('Stop').Tag = $ui
        $menu.Items[0].Add_Click({ Show-GuidedWindow $this.Tag }); $menu.Items[1].Add_Click({ $this.Tag.window.Close() })
        $t.Tag = $ui; $t.ContextMenuStrip = $menu
        $t.Add_MouseClick({ if ($_.Button -eq 'Left') { Show-GuidedWindow $this.Tag } })
        $ui.spot = $t
    }
    $ui.spot.Visible = $true; $ui.window.Hide()
}
# An update to know about: beside the button, and on the gnome in the tray. Empty when there is none.
function Set-GuidedNews($ui, $text) {
    $ui.news = $text
    if ($text) { $ui.UpdateNote.Text = $text }
    $ui.UpdateNote.Foreground = GuidedBrush $(if ($text) { 'accent' } else { 'soft' })
    if ($ui.spot) { $ui.spot.Text = if ($text) { "GuidedAI: $text" } else { 'GuidedAI' } }
}
function Show-GuidedWindow($ui) {
    $ui.window.Show(); $ui.window.WindowState = 'Normal'; [void]$ui.window.Activate()
    if ($ui.spot) { $ui.spot.Visible = $false }
}
function Add-GuidedLine($ui, $text, $color = 'soft') {
    $t = New-Object Windows.Controls.TextBlock
    $t.TextWrapping = 'Wrap'; $t.FontSize = 12; $t.Margin = '0,0,0,6'
    $time = New-Object Windows.Documents.Run ('{0:HH:mm}   ' -f (Get-Date)); $time.Foreground = GuidedBrush 'muted'
    $rest = New-Object Windows.Documents.Run $text; $rest.Foreground = GuidedBrush $color
    $t.Inlines.Add($time); $t.Inlines.Add($rest)
    [void]$ui.Log.Children.Add($t)
    while ($ui.Log.Children.Count -gt 200) { $ui.Log.Children.RemoveAt(0) }
    $ui.Scroll.ScrollToEnd()
}
function Set-GuidedStatus($ui, $color, $title, $note, $have) {
    # Only while nobody can answer. The Claude app on its own is a common surprise.
    $row = if ($have.claude -in 'missing', 'signin' -and $have.gpt -ne 'ready') { 'Visible' } else { 'Collapsed' }
    if ("$($ui.SetupRow.Visibility)" -ne $row) { $ui.SetupRow.Visibility = $row }
    $words, $button = if ($have.claude -eq 'signin') { 'Claude Code is installed. Sign in with your paid Claude plan.', 'Sign in' } else { 'One click adds Claude Code, which the Claude app doesn''t bring along. Needs a paid Claude plan.', 'Set up Claude' }
    if ($ui.SetupNote.Text -ne $words) { $ui.SetupNote.Text = $words; $ui.Setup.Content = $button }
    if ($ui.Status.Text -ne $title) { $ui.Status.Text = $title; $ui.window.Title = "GuidedAI: $title" }
    if ($ui.Note.Text -ne $note) { $ui.Note.Text = $note }
    $ui.Dot.Fill = GuidedBrush $color
    foreach ($one in 'claude', 'gpt') {
        $words, $c = switch ($have[$one]) { 'ready' { 'Ready', 'success' } 'signin' { 'Sign in needed', 'warning' } 'missing' { 'Not installed', 'muted' } default { 'Checking', 'muted' } }
        $label = $ui[$one]
        if ($label.Text -ne $words) { $label.Text = $words; $label.Foreground = GuidedBrush $c }
    }
}
