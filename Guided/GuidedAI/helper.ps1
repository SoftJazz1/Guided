# GuidedAI helper. Guided draws a question as small colored squares in the top-left corner of the game window. This script
# reads them, asks your own Claude Code or Codex (GPT), and spells the answer with empty sound files in the signals folder next to
# this file: Guided asks the game which of them are there. The answer is also saved in Inbox.lua, for the next /reload.
#
# What it can and can't do:
#   - it looks at that corner only, and only while the game window is the one showing there
#   - it presses no keys, moves no mouse, and doesn't touch the game's memory, files or connection
#   - it writes only to this folder and %LOCALAPPDATA%\GuidedAI (and a desktop shortcut, plus one in your Startup folder if you switch on Start with Windows)
#   - it removes the GuidedAI_ folders that versions up to 1.6.1 made in Interface\AddOns, if nothing else is in them
#   - only when you press Set up Claude does it run Anthropic's installer and sign-in (setup-claude.ps1)
#   - every 30 minutes it asks Guided's GitHub page for the newest version number, to tell you about an update
#   - only when you press Update, it gets the newest Guided from that page and writes it to Interface\AddOns\Guided (see update.ps1)
#   - the AI runs locked: it can search the web and use the quest and item facts, and nothing else (see $Lock and $GptOff)
# Adapted from "WoW AI" by chelinho139 (MIT license, see THIRD-PARTY-LICENSE.txt).
param(
    [string]$AddOns = (Split-Path (Split-Path $PSScriptRoot)),
    [string]$Data = (Join-Path $env:LOCALAPPDATA 'GuidedAI'),
    [string]$Claude = '',  # tests: where the programs are, or none
    [string]$Gpt = '',
    [string]$Image = '',   # tests: read this picture instead of the screen
    [string]$Game = '',    # tests: pretend this game is running
    [int]$Seconds = 0,     # tests: stop after this long
    [string]$Startup = [Environment]::GetFolderPath('Startup'),
    [string]$Feed = 'https://api.github.com/repos/SoftJazz1/Guided/releases/latest', # where Update looks
    [int]$LookAfter = 60,  # tests: seconds until the first look for an update
    [switch]$Update,       # tests: press Update once ready
    [switch]$NoShortcut,
    [switch]$Quiet         # start minimized
)
$ErrorActionPreference = 'Stop'
$Given = $PSBoundParameters
$Signals, $Wait = 300, 180
$Tools = 'WebSearch,Read,Grep,Glob'
# --restricted: no commands, no settings, plugins or hooks of yours, and files only from the facts folder.
# --strict-mcp-config: none of your connected services, such as mail. dontAsk: whatever isn't listed is refused.
$Lock = @('--restricted', '--strict-mcp-config', '--disable-slash-commands', '--tools', $Tools, '--allowedTools', $Tools,
    '--disallowedTools', 'Bash,PowerShell,Edit,Write,NotebookEdit,WebFetch,Agent', '--permission-mode', 'dontAsk')
# Codex has no list of allowed tools, so everything that could touch the PC or an account is switched off, your own settings
# are ignored, and what is left can't write. It can't read files either: the helper looks the quest facts up for it.
$GptOff = 'shell_tool', 'unified_exec', 'apps', 'plugins', 'remote_plugin', 'hooks', 'multi_agent', 'view_image', 'image_generation', 'computer_use',
    'browser_use', 'browser_use_external', 'in_app_browser', 'goals', 'memories', 'js_repl', 'workspace_dependencies', 'skill_mcp_dependency_install'
$GptLock = @('--ignore-user-config', '--ignore-rules', '--skip-git-repo-check', '--json', '-c', 'sandbox_mode="read-only"', '-c', 'approval_policy="never"',
    '-c', 'web_search="live"', '-c', 'model_reasoning_effort="low"', '-c', 'project_doc_max_bytes=0')

Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.IO; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text;
public class GuidedStrip {
    // Guided draws dots of one pixel, almost black. When those can't be read it draws large bright ones.
    class Size { public int Cell, Row, Rows; }
    static readonly Size[] Sizes = { new Size { Cell = 1, Row = 800, Rows = 11 }, new Size { Cell = 4, Row = 200, Rows = 48 } };
    [StructLayout(LayoutKind.Sequential)] public struct P { public int X, Y; }
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref P p);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(P p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint how);
    public static void Aware() { SetProcessDPIAware(); }
    public int Id; public string Text;
    static bool Shows(IntPtr game, int x, int y) { P p; p.X = x; p.Y = y; return GetAncestor(WindowFromPoint(p), 2) == game; }
    static Bitmap Grab(int x, int y, int w, int h) {
        var b = new Bitmap(w, h, PixelFormat.Format32bppRgb);
        using (var g = Graphics.FromImage(b)) g.CopyFromScreen(x, y, 0, 0, b.Size);
        return b;
    }
    // Another window over that corner is never read.
    public static GuidedStrip FromScreen(IntPtr game) {
        if (IsIconic(game)) return null;
        P p; p.X = 0; p.Y = 0;
        if (!ClientToScreen(game, ref p) || !Shows(game, p.X + 2, p.Y + 2)) return null;
        try {
            foreach (var z in Sizes) {
                using (var b = Grab(p.X, p.Y, 6 * z.Cell, z.Cell)) if (Level(b, z) == 0) continue;
                int w = z.Row * z.Cell, h = z.Rows * z.Cell;
                if (!Shows(game, p.X + w - 2, p.Y + 2) || !Shows(game, p.X + 2, p.Y + h - 2) || !Shows(game, p.X + w - 2, p.Y + h - 2)) continue;
                using (var b = Grab(p.X, p.Y, w, h)) { var m = Decode(b, z); if (m != null) return m; }
            }
        } catch (System.ComponentModel.Win32Exception) { }
        return null;
    }
    public static GuidedStrip FromFile(string file) { using (var b = new Bitmap(file)) foreach (var z in Sizes) { var m = Decode(b, z); if (m != null) return m; } return null; }
    static int Value(Color c, int level) { return (c.R >= level ? 4 : 0) + (c.G >= level ? 2 : 0) + (c.B >= level ? 1 : 0); }
    static Color At(Bitmap b, Size z, int i) { return b.GetPixel(i % z.Row * z.Cell + z.Cell / 2, i / z.Row * z.Cell + z.Cell / 2); }
    // The first dots are always the same. How bright they are tells on from off; 0 means there is no message.
    static int Level(Bitmap b, Size z) {
        int most = 0, all = 0;
        for (int i = 0; i < 6; i++) { var c = At(b, z, i); most = Math.Max(most, Math.Max(c.R, Math.Max(c.G, c.B))); }
        if (most < 16) return 0;
        int level = most / 2 + 1;
        for (int i = 0; i < 6; i++) all = all * 8 + Value(At(b, z, i), level);
        return all >> 2 == 0xC71B ? level : 0;
    }
    static GuidedStrip Decode(Bitmap b, Size z) {
        if (b.Width < z.Row * z.Cell || b.Height < z.Rows * z.Cell) return null;
        int level = Level(b, z); if (level == 0) return null;
        var bytes = new byte[z.Row * z.Rows * 3 / 8]; int n = 0, held = 0, bits = 0, need = 6;
        for (int i = 0; i < z.Row * z.Rows && n < need; i++) {
            held = held * 8 + Value(At(b, z, i), level); bits += 3;
            if (bits < 8) continue;
            bits -= 8; bytes[n++] = (byte)(held >> bits); held &= (1 << bits) - 1;
            if (n == 6) { need = 8 + bytes[4] * 256 + bytes[5]; if (need > bytes.Length) return null; }
        }
        if (n < need) return null;
        int s = 0, t = 0;
        for (int i = 2; i < need - 2; i++) { s = (s + bytes[i]) % 255; t = (t + s) % 255; }
        if (bytes[need - 2] != s || bytes[need - 1] != t) return null;
        return new GuidedStrip { Id = bytes[2] * 256 + bytes[3], Text = Encoding.UTF8.GetString(bytes, 6, need - 8) };
    }
    // The quest lines that fit a question best: rare words count most, then quests Guided named, then the player's zone.
    static readonly string Common = " the and for are you what where who how when which can does this that with from there next should have get need want quest quests near here level player inside about them they his her will was not any all out one two more tell give gives find guided step route done log ready hand your now ";
    static System.Collections.Generic.HashSet<string> Words(string s) {
        var o = new System.Collections.Generic.HashSet<string>();
        foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches((s ?? "").ToLowerInvariant().Replace("'", "").Replace("\u2019", ""), @"[\p{L}\d]{2,}")) if (Common.IndexOf(" " + m.Value + " ") < 0) o.Add(m.Value);
        return o;
    }
    public static string Look(string[] lines, string question, string before, string game) {
        var sets = new System.Collections.Generic.List<System.Collections.Generic.HashSet<string>>(); var seen = new System.Collections.Generic.Dictionary<string, int>();
        foreach (var l in lines) { var w = Words(l); sets.Add(w); foreach (var x in w) { int n; seen.TryGetValue(x, out n); seen[x] = n + 1; } }
        var zone = System.Text.RegularExpressions.Regex.Match(game ?? "", @"Where: ([^\d(\n]+)"); var lev = System.Text.RegularExpressions.Regex.Match(game ?? "", @"level (\d+)");
        var named = new System.Collections.Generic.HashSet<string>(); foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(game ?? "", @"\((?:quest )?(\d{1,6})")) named.Add(m.Groups[1].Value);
        bool around = System.Text.RegularExpressions.Regex.IsMatch(question ?? "", @"(?i)\b(near|nearby|here|around|zone|next|now|close|closest)\b");
        var ask = Words(question); var old = Words(before); var place = Words(zone.Success ? zone.Groups[1].Value : "");
        var score = new double[lines.Length]; var order = new int[lines.Length];
        for (int i = 0; i < lines.Length; i++) {
            order[i] = i; var w = sets[i]; string head = lines[i].Split('|').Length > 1 ? lines[i].Split('|')[1] : ""; var name = Words(head); double s = 0;
            foreach (var x in ask) if (w.Contains(x)) s += Math.Log(1.0 + lines.Length / (double)seen[x]) * (name.Contains(x) ? 2 : 1);
            foreach (var x in old) if (w.Contains(x) && !ask.Contains(x)) s += Math.Log(1.0 + lines.Length / (double)seen[x]) * 0.4;
            if (around) foreach (var x in place) if (w.Contains(x)) s += 3;
            if (named.Contains(lines[i].Split(' ')[0])) s += around ? 9 : 5;
            var q = System.Text.RegularExpressions.Regex.Match(lines[i], @"quest level (\d+)");
            if (around && s > 0 && q.Success && lev.Success && Math.Abs(int.Parse(q.Groups[1].Value) - int.Parse(lev.Groups[1].Value)) > 6) s *= 0.4;
            score[i] = -s;
        }
        Array.Sort(score, order); var o = new StringBuilder();
        for (int k = 0; k < Math.Min(24, order.Length) && -score[k] > Math.Max(1.5, Math.Min(4.5, -score[0] * 0.2)) && o.Length < 9000; k++) { var l = lines[order[k]]; o.Append(l.Length > 520 ? l.Substring(0, 520) + "..." : l).Append('\n'); }
        return o.ToString();
    }
    // One line for each item: what Guided ships, and what the player's own QuestieDB says, each with its name.
    static string[] Parts(string l) { return l.Split(new[] { " | " }, 3, StringSplitOptions.None); }
    public static string[] Merge(string[] shipped, string[] own) {
        var all = new System.Collections.Generic.SortedDictionary<string, string>(StringComparer.Ordinal);
        foreach (var l in shipped) { var p = Parts(l); if (p.Length == 3) all[ItemKey(p) + "\n" + all.Count] = p[0] + " | " + p[1] + " | WoWSims: " + p[2]; }
        var first = new System.Collections.Generic.Dictionary<string, string>(); foreach (var k in all.Keys) { var n = k.Split('\n')[0]; if (!first.ContainsKey(n)) first[n] = k; }
        foreach (var l in own) {
            var p = Parts(l); if (p.Length != 3) continue; string at;
            if (first.TryGetValue(ItemKey(p), out at) && all[at].IndexOf(" | QuestieDB: ") < 0) all[at] += " | QuestieDB: " + p[2]; else all[ItemKey(p) + "\n" + all.Count] = p[0] + " | " + p[1] + " | QuestieDB: " + p[2];
        }
        var o = new string[all.Count]; all.Values.CopyTo(o, 0); return o;
    }
    static string ItemKey(string[] p) { return p[0] + "|" + System.Text.RegularExpressions.Regex.Match(p[1], @"item level (\d+)").Groups[1].Value; }
    // How alike two words are: the same, the start of it ("wyrm" for Wyrmthalak), or a slip of the finger.
    static double Alike(string q, string w) {
        if (q == w) return 1;
        if (q.Length >= 4 && w.StartsWith(q, StringComparison.Ordinal)) return 0.9;
        if (w.Length >= 4 && q.StartsWith(w, StringComparison.Ordinal) && q.Length - w.Length <= 2) return 0.85;
        int may = q.Length >= 8 ? 2 : q.Length >= 5 ? 1 : 0;
        if (may == 0 || Math.Abs(q.Length - w.Length) > may) return 0;
        var d = new int[q.Length + 1, w.Length + 1];
        for (int i = 0; i <= q.Length; i++) for (int j = 0; j <= w.Length; j++) {
            if (i == 0 || j == 0) { d[i, j] = i + j; continue; }
            d[i, j] = Math.Min(Math.Min(d[i - 1, j], d[i, j - 1]) + 1, d[i - 1, j - 1] + (q[i - 1] == w[j - 1] ? 0 : 1));
            if (i > 1 && j > 1 && q[i - 1] == w[j - 2] && q[i - 2] == w[j - 1]) d[i, j] = Math.Min(d[i, j], d[i - 2, j - 2] + 1);
        }
        return d[q.Length, w.Length] <= may ? 0.75 : 0;
    }
    static readonly string Asking = " of in on is it at to do drop drops dropped droprate dropchance derops rate rates chance percent percentage loot loots item items boss bosses lookup look up search forever classic wow data database man please much many often farm best good better buy sell sold vendor craft make made or my me go so if be by an as we us im ive whats wheres everywhere say says think know level wrong right really still here there then just like use used wear gear upgrade upgrades weapon weapons armor kill find its thanks thank great cool nice ok okay yes no sure hello hey hi why something anything someone gold money time again wait stop help try more dont cant didnt isnt im youre show list ";
    // The items a question names, also when only part of the name is there or it's misspelled, and what a boss in the question drops.
    public static string LookItems(string[] lines, string question, string before) {
        var found = Items(lines, question); return found.Length > 0 || Items0(question).Count > 0 ? found : Items(lines, before);
    }
    static System.Collections.Generic.List<string> Items0(string text) {
        var o = new System.Collections.Generic.List<string>();
        foreach (var w in Words(text)) { if (Asking.IndexOf(" " + w + " ") >= 0) continue; if (w.Length >= 5 && (Alike(w, "drops") > 0 || Alike(w, "droprate") > 0)) continue; o.Add(w); }
        return o;
    }
    static string Items(string[] lines, string question) {
        var ask = Items0(question); if (ask.Count == 0 || lines.Length == 0) return "";
        var names = new System.Collections.Generic.HashSet<string>[lines.Length]; var from = new System.Collections.Generic.HashSet<string>[lines.Length]; var seen = new System.Collections.Generic.Dictionary<string, int>();
        for (int i = 0; i < lines.Length; i++) {
            var p = Parts(lines[i]); names[i] = Words(p[0]); from[i] = Words(p.Length > 2 ? p[2] : "");
            foreach (var x in names[i]) { int n; seen.TryGetValue(x, out n); seen[x] = n + 1; } foreach (var x in from[i]) if (!names[i].Contains(x)) { int n; seen.TryGetValue(x, out n); seen[x] = n + 1; }
        }
        // For every word asked, the words in the list it can stand for. An exact one rules out the guesses.
        var like = new System.Collections.Generic.Dictionary<string, double>[ask.Count];
        for (int a = 0; a < ask.Count; a++) {
            like[a] = new System.Collections.Generic.Dictionary<string, double>(); bool exact = seen.ContainsKey(ask[a]);
            foreach (var w in seen.Keys) { double s = Alike(ask[a], w); if (s > 0 && (!exact || s >= 0.85)) like[a][w] = s; }
        }
        Func<string, double> weight = x => Math.Log(1.0 + lines.Length / (double)seen[x]);
        var score = new double[lines.Length]; var order = new int[lines.Length];
        for (int i = 0; i < lines.Length; i++) {
            order[i] = i; double name = 0, whole = 0, source = 0; int hits = 0, there = 0;
            foreach (var x in names[i]) whole += weight(x);
            for (int a = 0; a < ask.Count; a++) {
                double best = 0, other = 0;
                foreach (var x in like[a]) { if (names[i].Contains(x.Key)) best = Math.Max(best, x.Value * weight(x.Key)); if (from[i].Contains(x.Key)) other = Math.Max(other, x.Value * weight(x.Key)); }
                if (best > 0) hits++; if (other > 0) there++; name += best; source += other;
            }
            // Enough of the name, or enough of who drops it. One common word is neither.
            double n1 = name > 0 && (hits >= 2 && name >= whole * 0.45 || name >= whole * 0.6) ? name * (0.6 + 0.4 * Math.Min(1, name / whole)) : 0;
            double n2 = there >= 2 || there == 1 && source > 5.5 && ask.Count == 1 && ask[0].Length >= 4 ? source * 0.8 : 0;
            score[i] = -Math.Max(n1, n2);
        }
        Array.Sort(score, order); var o = new StringBuilder();
        for (int k = 0; k < Math.Min(30, order.Length) && score[k] < 0 && -score[k] >= -score[0] * 0.6 && o.Length < 6000; k++) { var l = lines[order[k]]; o.Append(l.Length > 420 ? l.Substring(0, 420) + "..." : l).Append('\n'); }
        return o.ToString();
    }
    // Every byte that isn't a plain letter or sign becomes \ddd, so an answer can never be anything but text to the game.
    public static string Lua(string s) {
        var o = new StringBuilder("\"");
        foreach (byte c in Encoding.UTF8.GetBytes(s ?? "")) if (c < 32 || c > 126 || c == '"' || c == '\\') o.Append('\\').Append(((int)c).ToString("000")); else o.Append((char)c);
        return o.Append('"').ToString();
    }
}
// Spells a message with files that are there or not: 1024 of them, one for each bit of a piece, and a clock that says a new
// piece is ready. Works beside the window and repeats itself, because the game may have been busy or in the background.
public static class GuidedAir {
    public const int Bits = 1024, Piece = 122;
    static System.Threading.Thread worker; static volatile int turn;
    public static void Stop() { turn++; var w = worker; if (w != null) w.Join(3000); }
    // False when the file stayed busy.
    static bool Put(string file, bool there) {
        for (int i = 0; i < 6; i++) {
            try { if (there) File.WriteAllBytes(file, new byte[0]); else File.Delete(file); return true; }
            catch (IOException) { } catch (UnauthorizedAccessException) { }
            System.Threading.Thread.Sleep(15); // the game was looking at it
        }
        return false;
    }
    public static byte[][] Pieces(int id, string text) {
        var all = Encoding.UTF8.GetBytes(text); int total = Math.Max(1, (all.Length + Piece - 1) / Piece); var o = new byte[total][];
        for (int n = 0; n < total; n++) {
            var b = new byte[Bits / 8]; b[0] = (byte)(id / 256); b[1] = (byte)(id % 256); b[2] = (byte)n; b[3] = (byte)total;
            Array.Copy(all, n * Piece, b, 4, Math.Min(Piece, all.Length - n * Piece));
            int s = 0, t = 0; for (int i = 0; i < 126; i++) { s = (s + b[i]) % 255; t = (t + s) % 255; }
            b[126] = (byte)s; b[127] = (byte)t; o[n] = b;
        }
        return o;
    }
    public static void Say(string folder, int id, string text, int hold, int seconds) {
        Stop(); int mine = turn; var pieces = Pieces(id, text); var before = worker;
        worker = new System.Threading.Thread(() => { try { if (before != null) before.Join(); Run(folder, pieces, mine, hold, seconds); } catch (Exception) { } });
        worker.IsBackground = true; worker.Start();
    }
    static void Run(string folder, byte[][] pieces, int mine, int hold, int seconds) {
        string bit = Path.Combine(folder, "bit"), clk = Path.Combine(folder, "clk"); Directory.CreateDirectory(bit); Directory.CreateDirectory(clk);
        var names = new string[Bits]; var there = new bool[Bits];
        for (int i = 0; i < Bits; i++) { names[i] = Path.Combine(bit, i.ToString("0000") + ".wav"); there[i] = File.Exists(names[i]); }
        var clock = new[] { Path.Combine(clk, "0.wav"), Path.Combine(clk, "1.wav") };
        int side = File.Exists(clock[0]) ? 0 : 1; var until = DateTime.UtcNow.AddSeconds(seconds);
        while (turn == mine && DateTime.UtcNow < until) {
            foreach (var p in pieces) {
                if (turn != mine || DateTime.UtcNow > until) return;
                // Nothing counts until every file is right: a busy one is tried again before the clock says the piece is ready.
                while (!(Put(clock[0], false) & Put(clock[1], false))) if (turn != mine || DateTime.UtcNow > until) return;
                for (int wrong = 1; wrong > 0; ) {
                    wrong = 0;
                    for (int i = 0; i < Bits; i++) {
                        bool on = (p[i / 8] >> (7 - i % 8) & 1) == 1;
                        if (on == there[i]) continue;
                        if (turn != mine || DateTime.UtcNow > until) return;
                        if (Put(names[i], on)) there[i] = on; else wrong++;
                    }
                }
                side = 1 - side;
                while (!Put(clock[side], true)) if (turn != mine || DateTime.UtcNow > until) return;
                for (int w = 0; w < hold && turn == mine; w += 20) System.Threading.Thread.Sleep(20);
            }
        }
    }
}
'@
[GuidedStrip]::Aware()

$Utf8 = New-Object Text.UTF8Encoding $false
$Own = Join-Path $AddOns 'Guided\GuidedAI'
$Box = Join-Path $Own 'signals'
$FactsDir = Join-Path $Data 'facts'
$StateFile = Join-Path $Data 'state.json'
$UpdatedFile = Join-Path $Data 'updated.txt'
$ClientDir = Split-Path (Split-Path $AddOns)

$ui = $null
if (-not $Image) { . (Join-Path $PSScriptRoot 'window.ps1'); [GuidedShell]::Own() }
$Shades = @{ Gray = 'soft'; White = 'text'; Green = 'success'; Yellow = 'warning' }
function Say($text, $color = 'Gray') {
    Write-Host ('{0:HH:mm}  {1}' -f (Get-Date), $text) -ForegroundColor $color
    if ($ui) { Add-GuidedLine $ui $text $Shades[$color] }
}
# Before there is a window to say it in.
function Stop-Here($text, $code) { Say $text Yellow; if (-not $Image) { [void][Windows.MessageBox]::Show($text, 'GuidedAI') }; exit $code }
function Save($file, $text) {
    $new = "$file.new"
    [IO.File]::WriteAllText($new, $text, $Utf8)
    # The game may be reading the old one right now.
    for ($i = 0; $i -lt 5; $i++) { try { Move-Item -LiteralPath $new -Destination $file -Force; return } catch { Start-Sleep -Milliseconds 40 } }
    Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue
}
function Now { [int64]([DateTime]::UtcNow - [DateTime]'1970-01-01').TotalSeconds }

if (-not $Image -and ((Split-Path $AddOns -Leaf) -ne 'AddOns' -or -not (Test-Path (Join-Path $AddOns 'Guided\Guided.toc')))) {
    Stop-Here 'Start this from inside the game folder: Interface\AddOns\Guided\GuidedAI.' 1
}
$sha = [Security.Cryptography.SHA256]::Create()
$name = [BitConverter]::ToString($sha.ComputeHash($Utf8.GetBytes($AddOns.ToLower()))).Substring(0, 23)
$mutex = New-Object Threading.Mutex $false, "GuidedAI $name"
$mine = $false
try { $mine = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
# Opened again: the one already running makes room.
$leave = New-Object Threading.EventWaitHandle $false, 'AutoReset', "GuidedAI leave $name"
if (-not $mine) {
    [void]$leave.Set()
    try { $mine = $mutex.WaitOne(8000) } catch [Threading.AbandonedMutexException] { $mine = $true }
    [void]$leave.Reset()
}
if (-not $mine) { Stop-Here 'An older GuidedAI is still running. Close its window, then open this again.' 2 }

New-Item -ItemType Directory -Force $Data, $FactsDir, (Join-Path $Data 'gpt') | Out-Null
$state = @{ arms = 0; armed = ''; session = ''; agent = ''; last = ''; shortcut = $false; facts = ''; asked = $false; tray = $false }
if (Test-Path $StateFile) { try { $old = Get-Content -Raw $StateFile | ConvertFrom-Json; foreach ($k in @($state.Keys)) { if ($null -ne $old.$k) { $state[$k] = $old.$k } } } catch { } }
function SaveState { Save $StateFile (ConvertTo-Json $state) }

# ---- what the game reads

$answer = @{ session = ''; got = 0; id = 0; text = $null; failed = $false; agent = '' }
$have = @{ claude = 'missing'; gpt = 'missing' } # or signin, or ready
# The last answer, for the next /reload.
function Publish {
    $lua = 'nil'
    if ($null -ne $answer.text) { $lua = '{session=' + [GuidedStrip]::Lua($answer.session) + ',id=' + $answer.id + ',agent="' + $answer.agent + '",failed=' + $answer.failed.ToString().ToLower() + ',text=' + [GuidedStrip]::Lua($answer.text) + '}' }
    Save (Join-Path $Own 'Inbox.lua') "-- GuidedAI writes its last answer here. The game reads it at the next /reload.`nGuidedAI_Inbox=$lua`n"
}
# And for right now.
function Tell {
    if (-not $state.armed -or $state.armed -ne $script:running) { return }
    $clean = { param($t) ([string]$t) -replace '[\x00\x1f]', ' ' }
    $words = @($answer.session, $have.claude, $have.gpt, (& $clean $state.facts), $answer.agent, [string][int]$answer.failed, (& $clean $answer.text)) -join [string][char]31
    [GuidedAir]::Say($Box, $answer.got, $words, 300, 90 + $words.Length / 40)
    Signal 'sig' $answer.got
}
# Versions up to 1.6.1 made 61 folders in AddOns. They go, but only if there is nothing in them that GuidedAI didn't make.
function Tidy {
    foreach ($dir in Get-ChildItem -LiteralPath $AddOns -Directory -Filter 'GuidedAI_*') {
        if ($dir.Name -notmatch '^GuidedAI_(S\d\d|Data)$' -or $dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $known = "$($dir.Name).toc", "$($dir.Name).toc.new", 'Inbox.lua', 'Inbox.lua.new', 'Data.lua', 'Data.lua.new'
        $strange = @(Get-ChildItem -LiteralPath $dir.FullName -Recurse -Force | Where-Object {
            $in = $_.FullName.Substring($dir.FullName.Length + 1)
            if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { $true }
            elseif ($_.PSIsContainer) { $dir.Name -ne 'GuidedAI_Data' -or $in -notmatch '^(parked\\)?(ack|sig|ctl)$|^parked$' }
            else { $in -notin $known -and ($dir.Name -ne 'GuidedAI_Data' -or $_.Length -gt 0 -or $in -notmatch '^(parked\\)?(ack|sig|ctl)\\[\w-]+\.wav$') }
        })
        if ($strange.Count) { Say "Left $($dir.Name) in AddOns alone, because something else is in it."; continue }
        try { Remove-Item -LiteralPath $dir.FullName -Recurse -Force } catch { } # busy: next time
    }
}

# ---- the signal files: all there before the game starts, taken away once it runs, put back one by one as signals

$Kinds = 'ctl', 'ack', 'sig', 'clk', 'bit'
$Parked = Join-Path $Box 'parked'
function Restore {
    [GuidedAir]::Stop()
    $made = -not (Test-Path (Join-Path $Box 'here.wav'))
    New-Item -ItemType Directory -Force $Box | Out-Null
    Raise 'here.wav'
    foreach ($kind in $Kinds) {
        $aside = Join-Path $Parked $kind; $dir = Join-Path $Box $kind
        if (Test-Path $aside) { if (Test-Path $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }; Move-Item -LiteralPath $aside -Destination $dir }
        New-Item -ItemType Directory -Force $dir | Out-Null
        $names = if ($kind -eq 'ctl') { 'off', 'on-0', 'on-1' } elseif ($kind -eq 'clk') { '0', '1' } elseif ($kind -eq 'bit') { 0..1023 | ForEach-Object { '{0:0000}' -f $_ } } else { 1..$Signals | ForEach-Object { '{0:000}' -f $_ } }
        foreach ($n in $names) { $f = Join-Path $dir "$n.wav"; if (-not [IO.File]::Exists($f)) { [IO.File]::WriteAllBytes($f, (New-Object byte[] 0)) } }
    }
    $state.armed = ''; SaveState
    if ($made) { $script:made = 1 }
}
function Raise($rel) {
    $file = Join-Path $Box $rel
    try { New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null; [IO.File]::WriteAllBytes($file, (New-Object byte[] 0)) } catch { }
}
# The game only knows files that were in place when it started.
function TooLate {
    if ($script:running -and $state.armed -ne $script:running -and (Test-Path (Join-Path $Parked 'ctl'))) { Say 'WoW was started before GuidedAI was ready. Close WoW and start it again to use it.' Yellow }
}
function Arm {
    [GuidedAir]::Stop()
    $state.arms = [int]$state.arms + 1
    try {
        New-Item -ItemType Directory -Force $Parked | Out-Null
        foreach ($kind in $Kinds) {
            $aside = Join-Path $Parked $kind; $dir = Join-Path $Box $kind
            if (-not (Test-Path $dir)) { continue }
            if (Test-Path $aside) { Remove-Item -LiteralPath $dir -Recurse -Force } else { Move-Item -LiteralPath $dir -Destination $aside }
        }
        Raise "ctl\on-$($state.arms % 2).wav"
        $state.armed = $script:running
    } catch { $state.armed = ''; Say 'A signal file was busy. Ask again in a moment.' Yellow }
    SaveState
}
function Signal($kind, $id) { if ($state.armed -and $state.armed -eq $script:running) { Raise ('{0}\{1:000}.wav' -f $kind, $id) } }

# ---- the quest facts Guided saved

$factsSeen = [DateTime]::MinValue
# Where items come from: the list Guided ships, and what this PC's own QuestieDB adds to it.
function MergeItems {
    $read = { param($file) if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllLines($file, $Utf8) } }
    Save (Join-Path $FactsDir 'items.txt') (([GuidedStrip]::Merge([string[]]@(& $read (Join-Path $PSScriptRoot 'items.txt')), [string[]]@(& $read (Join-Path $Data 'own-items.txt'))) -join "`n") + "`n")
}
function TakeFacts {
    $file = Get-ChildItem (Join-Path $ClientDir 'WTF\Account\*\SavedVariables\Guided.lua') -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc | Select-Object -Last 1
    if (-not $file -or $file.LastWriteTimeUtc -eq $script:factsSeen -or ([DateTime]::UtcNow - $file.LastWriteTimeUtc).TotalSeconds -lt 2) { return }
    $script:factsSeen = $file.LastWriteTimeUtc
    $lists = @{}; $list = $null; $key = ''; $ours = $false
    foreach ($line in [IO.File]::ReadAllLines($file.FullName, $Utf8)) {
        # Guided's own settings are in the same file.
        if ($line -match '^(\w+) = ') { $ours = $Matches[1] -eq 'GuidedAIFacts'; $list = $null; continue }
        if (-not $ours) { continue }
        if ($line -match '^\s*\["(quests|journeys|route|items)"\] = \{') { $list = New-Object Collections.Generic.List[string]; $lists[$Matches[1]] = $list }
        elseif ($line -match '^\s*\["key"\] = "([^"\\]*)"') { $key = $Matches[1] }
        elseif ($null -ne $list -and $line -match '^\s*(?:\[\d+\] = )?"(.*)",?(?: -- \[\d+\])?\s*$') { $list.Add(($Matches[1] -replace '\\(.)', '$1')) }
    }
    if (-not $key -or @('quests', 'journeys', 'route' | Where-Object { -not $lists.ContainsKey($_) }).Count -or $lists.quests.Count -lt 1) { return }
    if ($key -eq $state.facts -and (Test-Path (Join-Path $FactsDir 'quests.txt'))) { return }
    if ($lists.items) { Save (Join-Path $Data 'own-items.txt') (($lists.items -join "`n") + "`n"); $lists.Remove('items'); MergeItems }
    foreach ($n in @($lists.Keys)) { Save (Join-Path $FactsDir "$n.txt") (($lists[$n] -join "`n") + "`n") }
    $state.facts = $key; SaveState
    Say "Quest facts updated: $($lists.quests.Count) quests."
}

# ---- Claude and GPT

function FindClaude {
    if ($Claude) { if ($Claude -ne 'none') { return $Claude }; return }
    foreach ($f in (Join-Path $env:USERPROFILE '.local\bin\claude.exe'), (Join-Path $env:APPDATA 'npm\node_modules\@anthropic-ai\claude-code\bin\claude.exe'), (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\claude.exe')) { if (Test-Path $f) { return $f } }
    $c = Get-Command claude.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Path }
}
# Codex on its own, or the one inside the Codex app for Windows.
function FindGpt {
    if ($Gpt) { if ($Gpt -ne 'none') { return $Gpt }; return }
    $npm = Join-Path $env:APPDATA 'npm\node_modules\@openai'
    if (Test-Path $npm) { $f = Get-ChildItem $npm -Recurse -Filter codex.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if ($f) { return $f.FullName } }
    $c = Get-Command codex.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Path }
    $f = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'OpenAI\Codex\bin\*\codex.exe') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
    if ($f) { return $f.FullName }
}
function Launch($exe, $list, $folder) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $exe; $info.WorkingDirectory = $folder
    $info.Arguments = ($list | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $info.RedirectStandardOutput = $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $info.StandardErrorEncoding = $Utf8
    # How you signed in is left alone: the makers' terms don't allow a program like this to limit that.
    foreach ($k in 'CLAUDECODE', 'CLAUDE_CODE_ENTRYPOINT') { $info.EnvironmentVariables.Remove($k) }
    return [Diagnostics.Process]::Start($info)
}
# A quick question to one of the programs itself, such as whether you are signed in.
function Quick($exe, $list) {
    try {
        $p = Launch $exe $list $Data
        $p.StandardInput.Close(); $out = $p.StandardOutput.ReadToEndAsync(); $null = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit(8000)) { $p.Kill(); return @{ code = -1; out = '' } }
        return @{ code = $p.ExitCode; out = $out.Result }
    } catch { return @{ code = -1; out = '' } }
}
$gptOffArgs = $null
function CheckAgents {
    $exe = FindClaude
    $have.claude = if (-not $exe) { 'missing' } elseif ((Quick $exe @('auth', 'status')).out -match '"loggedIn":\s*false') { 'signin' } else { 'ready' }
    $exe = FindGpt; $script:gptOffArgs = $null
    if (-not $exe) { $have.gpt = 'missing' }
    elseif ((Quick $exe @('login', 'status')).code -ne 0) { $have.gpt = 'signin' }
    else {
        $have.gpt = 'ready'
        # Only switches this version knows, or it won't start. Without the first one it is never started at all.
        $known = @((Quick $exe @('features', 'list')).out -split "`n" | Where-Object { $_ -notmatch '\sremoved\s' } | ForEach-Object { ($_ -split '\s+')[0] })
        if ($known -contains $GptOff[0]) { $script:gptOffArgs = @($GptOff | Where-Object { $known -contains $_ } | ForEach-Object { '--disable'; $_ }) }
    }
    $script:checked = Get-Date
}
$Names = @{ claude = 'Claude'; gpt = 'GPT' }
# The one you picked, or the other when only that one is ready.
function Choose($use) {
    $other = if ($use -eq 'gpt') { 'claude' } else { 'gpt' }
    foreach ($one in $(if ($use -eq 'gpt') { 'gpt' } else { 'claude' }), $other) { if ($have[$one] -eq 'ready') { return $one } }
}
$job = $null
function StopJob {
    if ($script:job -and -not $script:job.p.HasExited) { & "$env:SystemRoot\System32\taskkill.exe" /PID $script:job.p.Id /T /F 2>&1 | Out-Null }
    $script:job = $null
}
function Finish($text, $failed) {
    $answer.id = $answer.got; $answer.failed = $failed
    $answer.text = if ($text.Length -gt 4000) { $text.Substring(0, 4000) + '...' } else { $text }
    Publish
    Tell
    if ($failed) { Say $text Yellow } else { Say "$($Names[$answer.agent]) answered." Green }
}
$lastText = ''
# What the conversation has heard already, so a follow-up carries only what is new. Counts once an answer came back.
$heard = @{ session = ''; facts = @{}; lines = @{} }
function Topic($line) { $n = $line.IndexOf(':'); if ($n -gt 0) { $line.Substring(0, $n) } else { $line } }
function Changed($facts, $old) {
    $lines = @($facts -split "`n" | Where-Object { $_ }); $now = @{}; foreach ($l in $lines) { $now[(Topic $l)] = $l }
    $out = @($lines | Where-Object { $old[(Topic $_)] -cne $_ })
    $gone = @($old.Keys | Where-Object { -not $now.ContainsKey($_) -and $_ -notmatch '^(Left out|Second choices|Gear list)' -and "$($now['Left out for lack of room'])".IndexOf($_) -lt 0 } | Sort-Object)
    if ($gone.Count) { $out += 'No longer true: ' + ($gone -join ', ') }
    return $out -join "`n"
}
function Fresh($block, $old) {
    $lines = @($block -split "`n" | Where-Object { $_ }); if (-not $lines.Count) { return '' }
    $new = @($lines | Where-Object { -not $old.ContainsKey($_) })
    $again = @($lines | Where-Object { $old.ContainsKey($_) } | Select-Object -First 8 | ForEach-Object { ($_ -split ' \| ')[0] })
    if ($again.Count) { $new += 'Also fitting, from the lines you got earlier in this chat: ' + ($again -join ', ') }
    return ($new -join "`n") + "`n"
}
function Ask($use, $facts, $text, $goOn) {
    $agent = Choose $use
    $answer.agent = [string]$agent
    if (-not $agent) { Finish 'No AI is ready on this PC yet. Guided''s Settings, AI shows how to add Claude or GPT.' $true; return }
    $id = [Guid]::Empty
    $goOn = $goOn -and $state.agent -eq $agent -and [Guid]::TryParse($state.session, [ref]$id)
    $rules = Join-Path $Data "rules-$agent.txt"
    $known = if ($goOn -and $heard.session -eq $state.session) { $heard } else { @{ facts = @{}; lines = @{} } }
    $news = if ($facts -and $known.facts.Count) { Changed $facts $known.facts } else { $facts }
    $say = if ($news -or -not $known.facts.Count) { "<game>`n$news`n</game>`n`n" } else { '' }
    $sent = @{ facts = $known.facts.Clone(); lines = $known.lines.Clone() }
    foreach ($l in $facts -split "`n") { if ($l) { $sent.facts[(Topic $l)] = $l } }
    if ($news -match '(?m)^No longer true: ') { $still = @($facts -split "`n" | ForEach-Object { Topic $_ }); foreach ($k in @($sent.facts.Keys)) { if ($k -notin $still) { $sent.facts.Remove($k) } } }
    if ($agent -eq 'claude') {
        $exe = FindClaude; $folder = $FactsDir
        $list = @('-p', '--output-format', 'json', '--model', 'sonnet', '--system-prompt-file', $rules) + $Lock
        if ($goOn) { $list += '--resume', $id.ToString() }
    } else {
        if (-not $script:gptOffArgs) { Finish 'This version of Codex can''t be locked the way Guided needs, so it wasn''t started. Update Codex, then press Check connection in Settings, AI.' $true; return }
        $exe = FindGpt; $folder = Join-Path $Data 'gpt'
        $list = @('exec'); if ($goOn) { $list += 'resume' }
        $list += $GptLock + $script:gptOffArgs + @('-c', "model_instructions_file='$rules'"); if ($goOn) { $list += $id.ToString() }
        $list += '-'
        $file = Join-Path $FactsDir 'quests.txt'
        if (Test-Path $file) {
            $hits = [GuidedStrip]::Look([IO.File]::ReadAllLines($file, $Utf8), $text, $(if ($goOn) { $script:lastText } else { '' }), $facts)
            $say += "<quests>`n" + (Fresh $hits $known.lines) + "</quests>`n`n"
            foreach ($l in $hits -split "`n") { if ($l) { $sent.lines[$l] = $true } }
        }
        $file = Join-Path $FactsDir 'journeys.txt'
        if (-not $goOn -and (Test-Path $file)) { $say += "<journeys>`n" + [IO.File]::ReadAllText($file, $Utf8) + "</journeys>`n`n" }
    }
    # The items the question names are looked up here, so the answer never starts from memory.
    $file = Join-Path $FactsDir 'items.txt'
    if (Test-Path $file) {
        $hits = [GuidedStrip]::LookItems([IO.File]::ReadAllLines($file, $Utf8), $text, $(if ($goOn) { $script:lastText } else { '' }))
        if ($hits) { $say += "<items>`n$(Fresh $hits $known.lines)</items>`n`n"; foreach ($l in $hits -split "`n") { if ($l) { $sent.lines[$l] = $true } } }
    }
    $script:lastText = $text
    try {
        $p = Launch $exe $list $folder
        $script:job = @{ p = $p; out = $p.StandardOutput.ReadToEndAsync(); err = $p.StandardError.ReadToEndAsync(); since = Get-Date; agent = $agent; sent = $sent }
        $bytes = $Utf8.GetBytes($say + $text)
        $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length); $p.StandardInput.Close()
    } catch { StopJob; Finish "$($Names[$agent]) couldn't be started." $true }
}
# What came back: the answer, the conversation's number, or why it failed.
function ReadClaude($out) {
    $r = $null
    try { $r = $out | ConvertFrom-Json } catch { }
    if (-not $r) { return @{} }
    if ($r.is_error) { return @{ why = [string]$r.result } }
    return @{ text = [string]$r.result; session = [string]$r.session_id }
}
function ReadGpt($out) {
    $got = @{}
    foreach ($line in $out -split "`n") {
        $e = $null
        try { $e = $line | ConvertFrom-Json } catch { }
        if (-not $e) { continue }
        if ($e.type -eq 'thread.started') { $got.session = [string]$e.thread_id }
        # Can't happen with the lock on. If it ever does, the answer isn't used.
        if ($e.item.type -in 'command_execution', 'file_change') { return @{ why = 'GPT tried to use the PC, so its answer was thrown away. Please report this to Guided.' } }
        if ($e.type -eq 'item.completed' -and $e.item.type -eq 'agent_message') { $got.text = [string]$e.item.text }
        if ($e.type -eq 'turn.failed') { $got.why = [string]$e.error.message } elseif ($e.type -eq 'error' -and -not $got.why) { $got.note = [string]$e.message }
    }
    if ($got.why) { $got.text = $null } elseif (-not $got.text) { $got.why = $got.note }
    return $got
}
function CheckJob {
    if (-not $script:job) { return }
    if (-not $script:job.p.HasExited) {
        if (((Get-Date) - $script:job.since).TotalSeconds -gt $Wait) { StopJob; Finish 'That took too long. Try again.' $true }
        return
    }
    $out, $err, $agent, $sent = $script:job.out.Result, $script:job.err.Result, $script:job.agent, $script:job.sent
    $script:job = $null
    $got = if ($agent -eq 'gpt') { ReadGpt $out } else { ReadClaude $out }
    if ($got.text) { $state.session = $got.session; $state.agent = $agent; SaveState; $script:heard = @{ session = $got.session; facts = $sent.facts; lines = $sent.lines }; Finish $got.text $false; return }
    $why = if ($got.why) { $got.why } elseif ($got.Count) { '' } else { ($err + ' ' + $out).Trim() }
    if ($why -match '(?i)/login|not logged in|authenticat|oauth|\b401\b|unauthorized') { $have[$agent] = 'signin'; $why = "$($Names[$agent]) is not signed in. Guided's Settings, AI shows how." }
    elseif ($why -match '(?i)unknown option|unexpected argument|unknown feature') { $why = "Your $($Names[$agent]) program is too old for this. Update it, then ask again." }
    elseif (-not $why) { $why = "$($Names[$agent]) gave no answer. Try again." }
    if ($why.Length -gt 300) { $why = $why.Substring(0, 300) }
    Finish $why $true
}

# ---- a message from the game: token, number, kind, which AI, what Guided knows, the question

function Handle($m) {
    $f = $m.Text.Split([char]31)
    if ($f.Count -ne 6 -or $f[0] -notmatch '^[0-9a-f]{8}$' -or $f[1] -ne [string]$m.Id -or $m.Id -lt 1 -or $m.Id -gt $Signals -or $f[2] -notin 'hello', 'check', 'new', 'ask' -or $f[3] -notin 'auto', 'claude', 'gpt') { return }
    $key = "$($f[0]) $($f[1]) $($f[2])"
    if ($key -eq $state.last) { return }
    $state.last = $key; SaveState
    if ($script:running -and $state.armed -ne $script:running) { Arm }
    StopJob
    # Someone may have installed or signed in to one meanwhile.
    if ($f[2] -eq 'check' -or (($have.Values -contains 'signin' -or $have.Values -notcontains 'ready') -and ((Get-Date) - $script:checked).TotalSeconds -gt 5)) { CheckAgents }
    $answer.session = $f[0]; $answer.got = $m.Id; $answer.text = $null
    [GuidedAir]::Stop()
    Publish
    Signal 'ack' $m.Id
    # Numbers go round. Those half a round ahead are made free again.
    foreach ($n in 145..155) { foreach ($kind in 'ack', 'sig') { try { [IO.File]::Delete((Join-Path $Box ('{0}\{1:000}.wav' -f $kind, (($m.Id + $n - 1) % $Signals + 1)))) } catch { } } }
    $script:linked = $script:running
    if ($f[2] -in 'hello', 'check') { $answer.agent = ''; $answer.failed = $false; Tell; Say 'Connected to the game.' Green; return }
    Say "You: $($f[5])" White
    Ask $f[3] $f[4] $f[5] ($f[2] -eq 'ask')
}

# ---- running

$running = '' # which run of the game this is
$gone = $null
function FindGame {
    if ($Game) { return @{ id = $Game; window = [IntPtr]::Zero } }
    foreach ($p in Get-Process Wow* -ErrorAction SilentlyContinue) {
        try { if ($p.MainWindowHandle -ne 0 -and (Split-Path $p.Path) -eq $ClientDir) { return @{ id = "$($p.Id) $($p.StartTime.Ticks)"; window = $p.MainWindowHandle } } } catch { }
    }
}
$linked = '' # the run of the game that has talked to us
$found = $null; $made = 0
function Prepare {
    Tidy
    foreach ($one in 'claude', 'gpt') { Save (Join-Path $Data "rules-$one.txt") ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'rules.txt'), $Utf8) + "`n" + [IO.File]::ReadAllText((Join-Path $PSScriptRoot "rules-$one.txt"), $Utf8)) }
    MergeItems
    CheckAgents
    $script:found = FindGame
    if ($script:found) { $script:running = $script:found.id }
    if (-not $script:found -or (-not $state.armed -and -not (Test-Path $Parked)) -or -not (Test-Path (Join-Path $Box 'here.wav'))) { Restore } else { TooLate }
    Publish
    # The desktop shortcut is made once. One from before GuidedAI had its own window is brought up to date.
    if (-not $NoShortcut -and $state.shortcut -is [bool]) {
        try {
            $link = Join-Path ([Environment]::GetFolderPath('Desktop')) 'GuidedAI.lnk'
            if (-not $state.shortcut -and -not (Test-Path $link)) { New-GuidedLink $link; Say 'Put a GuidedAI shortcut on your desktop.' }
            elseif ((Test-Path $link) -and (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath -like '*\Start GuidedAI.cmd') { New-GuidedLink $link }
            $state.shortcut = 2; SaveState
        } catch { }
    }
    Say 'GuidedAI is ready.' Green
    $words = @{ ready = 'ready'; signin = 'needs you to sign in'; missing = 'not installed' }
    Say "Claude: $($words[$have.claude]). GPT: $($words[$have.gpt])." $(if ($have.Values -contains 'ready') { 'Gray' } else { 'Yellow' })
    if ($script:made -and $script:running) { Say 'First time: quit the game completely and start it again.' Yellow }
    $script:began = $script:nextLook = $script:nextFacts = Get-Date
}
# Four times a second.
function Step {
    $t = Get-Date
    if ($t -ge $script:nextLook) {
        $script:nextLook = $t.AddSeconds(3)
        $script:found = FindGame
        if ($script:found) {
            $script:gone = $null
            if ($script:found.id -ne $script:running) { $script:running = $script:found.id; TooLate; if ($state.armed -and $state.armed -ne $script:running) { Restore } }
        } elseif ($script:running) {
            # A window the game remakes is not the end of the game.
            if (-not $script:gone) { $script:gone = $t } elseif (($t - $script:gone).TotalSeconds -gt 12) { $script:running = ''; $script:gone = $null; Restore; Publish }
        }
    }
    if ($t -ge $script:nextFacts) { $script:nextFacts = $t.AddSeconds(5); try { TakeFacts } catch { Say "The quest facts couldn't be read: $($_.Exception.Message)" Yellow } }
    try {
        $m = $null
        if ($Image) { if (Test-Path $Image) { $m = [GuidedStrip]::FromFile($Image) } } elseif ($script:found) { $m = [GuidedStrip]::FromScreen($script:found.window) }
        if ($m) { Handle $m }
        CheckJob
    } catch { Say "Something went wrong: $($_.Exception.Message)" Yellow }
}
# ---- the Set up Claude button. Anthropic's installer and sign-in run in a window of their own.
$script:setting = $script:asking = $null
function Start-Setup {
    if ($script:setting -and -not $script:setting.HasExited) { return }
    $list = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $PSScriptRoot 'setup-claude.ps1') + '"'
    $exe = FindClaude
    if ($exe) { $list += ' -Exe "' + $exe + '"' }
    $script:setting = Start-Process powershell.exe $list -PassThru
    $script:nextSetup = Get-Date
    Say 'Follow the steps in the window that opened.'
}
function CheckSetup {
    if (-not $script:setting -or (Get-Date) -lt $script:nextSetup) { return }
    $over = $script:setting.HasExited
    $script:nextSetup = (Get-Date).AddSeconds(5)
    # Asked beside the window, so nothing waits for it.
    $ask = $script:asking
    if ($ask -and -not $ask.p.HasExited -and -not $over) { if (((Get-Date) - $ask.at).TotalSeconds -gt 20) { try { $ask.p.Kill() } catch { }; $script:asking = $null }; return }
    if ($ask) { $script:asking = $null }
    if ($over -or ($ask -and $ask.p.ExitCode -eq 0 -and $ask.out.Wait(1000) -and $ask.out.Result -match '"loggedIn":\s*true')) { CheckAgents }
    elseif ($exe = FindClaude) { try { $p = Launch $exe @('auth', 'status') $Data; $p.StandardInput.Close(); $script:asking = @{ p = $p; at = Get-Date; out = $p.StandardOutput.ReadToEndAsync(); err = $p.StandardError.ReadToEndAsync() } } catch { }; return }
    if ($have.claude -eq 'ready') { $script:setting = $null; Say 'Claude is ready.' Green }
    elseif ($over) { $script:setting = $null; Say "Claude isn't ready yet. Press the button to try again." Yellow }
}
# ---- the Update button. It works beside the window, so nothing freezes meanwhile.
$script:updating = $null
function Start-Update {
    if ($script:updating) { return }
    if ($script:job) { $ui.UpdateNote.Text = 'Wait for the answer first.'; return }
    $step = [hashtable]::Synchronized(@{ text = 'Looking' })
    $shell = [PowerShell]::Create()
    [void]$shell.AddScript([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'update.ps1'))).AddParameters(@{ AddOns = $AddOns; Data = $Data; Feed = $Feed; Step = $step })
    $ui.Update.IsEnabled = $false; $ui.Update.Opacity = 0.5; Set-GuidedNews $ui ''
    $script:updating = @{ shell = $shell; step = $step; run = $shell.BeginInvoke() }
}
function CheckUpdate {
    $u = $script:updating
    if (-not $u) { return }
    if (-not $u.run.IsCompleted) { $ui.UpdateNote.Text = $u.step.text + '...'; return }
    $script:updating = $null
    try { $r = @($u.shell.EndInvoke($u.run))[-1] } catch { $r = $null } finally { $u.shell.Dispose() }
    if (-not $r) { $r = @{ ok = $false; text = "The update didn't work. Nothing was reported back." } }
    $ui.Update.IsEnabled = $true; $ui.Update.Opacity = 1
    $ui.UpdateNote.Text = $r.text; Show-Version
    Say $r.text $(if ($r.ok) { 'Green' } else { 'Yellow' })
    if (-not $r.restart) { return }
    # The new GuidedAI says this one last thing, and takes over from this one.
    $then = if (-not $script:running) { '' } elseif ($r.fresh) { ' Close WoW and start it again to finish.' } else { ' Type /reload in the game to finish.' }
    Save $UpdatedFile ($r.text + $then)
    $more = foreach ($k in $Given.Keys) { if ($k -in 'Quiet', 'Seconds', 'Update') { continue }; if ($Given[$k] -is [switch]) { "-$k" } else { "-$k `"$($Given[$k])`"" } }
    Start-Process (Join-Path $env:SystemRoot 'System32\conhost.exe') ('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $PSScriptRoot 'helper.ps1') + '" ' + ($more -join ' ')) -WorkingDirectory $PSScriptRoot -WindowStyle Minimized
}
# Looks for a new version every 30 minutes and only says so. Without an answer it stays quiet and looks again next time.
$script:looking = $null; $script:newsTold = ''; $script:nextNews = (Get-Date).AddSeconds($LookAfter)
function CheckLook {
    $l = $script:looking
    if (-not $l) {
        if ((Get-Date) -lt $script:nextNews -or $script:updating) { return }
        $script:nextNews = (Get-Date).AddMinutes(30)
        $shell = [PowerShell]::Create()
        [void]$shell.AddScript([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'update.ps1'))).AddParameters(@{ AddOns = $AddOns; Data = $Data; Feed = $Feed; Step = @{}; Look = $true })
        $script:looking = @{ shell = $shell; run = $shell.BeginInvoke() }
        return
    }
    if (-not $l.run.IsCompleted) { return }
    $script:looking = $null
    try { $r = @($l.shell.EndInvoke($l.run))[-1] } catch { $r = $null } finally { $l.shell.Dispose() }
    if (-not $r -or -not $r.fresh -or $script:updating) { return }
    Set-GuidedNews $ui $r.text
    if ($script:newsTold -ne $r.version) { $script:newsTold = $r.version; Say $r.text Green }
}
function Done { $leave.WaitOne(0) -or ($Seconds -and ((Get-Date) - $script:began).TotalSeconds -ge $Seconds) } # opened again, or a test is over
# The version on disk, read at the start and after the Update button.
function Show-Version {
    try { if ([IO.File]::ReadAllText((Join-Path $AddOns 'Guided\Guided.toc')) -match '(?m)^## Version: (\S+)') { $ui.Version.Text = "Guided $($Matches[1])" } } catch { } # mid-update
}
function Show-State {
    if ($script:job) { Set-GuidedStatus $ui 'accent' "$($Names[$script:job.agent]) is thinking" 'The answer shows up in the game.' $have }
    elseif (-not $script:running) { Set-GuidedStatus $ui 'muted' 'Waiting for WoW' 'Open the game whenever you like.' $have }
    elseif ($script:linked -eq $script:running) { Set-GuidedStatus $ui 'success' 'Connected to WoW' "Ask with the AI button in Guided's window." $have }
    else { Set-GuidedStatus $ui 'accent' 'WoW is running' "Press the AI button in Guided's window to connect." $have }
}
try {
    if ($Image) {
        Prepare
        while (-not (Done)) { Step; Start-Sleep -Milliseconds 250 }
    } else {
        $ui = New-GuidedWindow @{
            startup = { param($yes) Set-GuidedStartup $Startup $yes; $state.asked = $true; SaveState }
            tray = { param($yes) $state.tray = $yes; SaveState }
            asked = { $state.asked = $true; SaveState }
            update = { Start-Update }
            setup = { Start-Setup }
        } (Test-GuidedStartup $Startup) ([bool]$state.tray) (-not $state.asked)
        Set-GuidedStatus $ui 'muted' 'Starting' 'One moment.' @{}
        Show-Version
        if (Test-Path $UpdatedFile) { $told = [IO.File]::ReadAllText($UpdatedFile); Remove-Item -LiteralPath $UpdatedFile -Force; $ui.UpdateNote.Text = $told; Say $told Green }
        $timer = New-Object Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(250)
        $prepared = $false
        $timer.Add_Tick({
            try {
                if (-not $script:prepared) { $script:prepared = $true; Prepare; if ($Update) { Start-Update } }
                if (Done) { $timer.Stop(); $ui.window.Close(); return }
                Step; Show-State; CheckUpdate; CheckLook; CheckSetup
            } catch { Say "Something went wrong: $($_.Exception.Message)" Yellow }
        })
        if ($Quiet -and $state.tray) { Hide-GuidedWindow $ui }
        elseif ($Quiet) { $ui.window.ShowActivated = $false; $ui.window.WindowState = 'Minimized'; $ui.window.Show() }
        else { $ui.window.Show(); [void]$ui.window.Activate() }
        [GuidedShell]::Console($false)
        $timer.Start()
        [Windows.Threading.Dispatcher]::Run()
    }
} finally { StopJob; try { Restore } catch { }; [GuidedAir]::Stop(); $mutex.ReleaseMutex() }
