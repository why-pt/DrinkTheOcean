using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Windows.Forms;

internal sealed class Launcher : Form
{
    static readonly string Library = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "DrinkTheOcean", "Versions");
    readonly ListBox versions = new ListBox();
    readonly Button play = new Button();

    Launcher()
    {
        Text = "Выпей океан";
        Font = new Font("Segoe UI", 11);
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(530, 335);
        MinimumSize = new Size(470, 325);
        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(18), ColumnCount = 1, RowCount = 3 };
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        Controls.Add(layout);
        layout.Controls.Add(new Label { Text = "Версии игры", AutoSize = true, Font = new Font(Font, FontStyle.Bold) });
        versions.Dock = DockStyle.Fill;
        versions.DoubleClick += (s,e) => Launch();
        versions.SelectedIndexChanged += (s,e) => play.Enabled = versions.SelectedItem != null;
        layout.Controls.Add(versions);
        var actions = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true };
        layout.Controls.Add(actions);
        play.Text = "Играть";
        play.AutoSize = true;
        play.Click += (s,e) => Launch();
        actions.Controls.Add(play);
        var import = new Button { Text = "Добавить ZIP…", AutoSize = true };
        import.Click += (s,e) => Import();
        actions.Controls.Add(import);
        AcceptButton = play;
        Reload(null);
    }

    void Reload(string selected)
    {
        Directory.CreateDirectory(Library);
        versions.Items.Clear();
        foreach (var dir in Directory.GetDirectories(Library).OrderByDescending(Directory.GetLastWriteTimeUtc))
            if (File.Exists(Path.Combine(dir, "DrinkTheOcean.exe")))
                versions.Items.Add(Path.GetFileName(dir));
        if (selected != null) versions.SelectedItem = selected;
        if (versions.SelectedIndex < 0 && versions.Items.Count > 0) versions.SelectedIndex = 0;
        play.Enabled = versions.SelectedItem != null;
    }

    void Launch()
    {
        if (versions.SelectedItem == null) return;
        string dir = Path.Combine(Library, versions.SelectedItem.ToString());
        try {
            Process.Start(new ProcessStartInfo(Path.Combine(dir, "DrinkTheOcean.exe")) { WorkingDirectory = dir });
            Close();
        } catch (Exception ex) { MessageBox.Show(this, ex.Message, Text); }
    }

    void Import()
    {
        using (var dialog = new OpenFileDialog { Filter = "Сборка игры (*.zip)|*.zip" }) {
            if (dialog.ShowDialog(this) != DialogResult.OK) return;
            string staging = Path.Combine(Path.GetDirectoryName(Library), Guid.NewGuid().ToString("N"));
            try {
                using (var zip = ZipFile.OpenRead(dialog.FileName)) {
                    var exe = zip.Entries.SingleOrDefault(e => String.Equals(e.Name, "DrinkTheOcean.exe", StringComparison.OrdinalIgnoreCase));
                    if (exe == null) throw new InvalidDataException("В архиве отсутствует DrinkTheOcean.exe.");
                    Directory.CreateDirectory(staging);
                    exe.ExtractToFile(Path.Combine(staging, "DrinkTheOcean.exe"));
                    var pack = zip.Entries.SingleOrDefault(e => String.Equals(e.Name, "DrinkTheOcean.pck", StringComparison.OrdinalIgnoreCase));
                    if (pack != null) pack.ExtractToFile(Path.Combine(staging, "DrinkTheOcean.pck"));
                }
                string title = Path.GetFileNameWithoutExtension(dialog.FileName);
                string dir = Path.Combine(Library, title);
                for (int i = 2; Directory.Exists(dir); i++) dir = Path.Combine(Library, title + " (" + i + ")");
                Directory.Move(staging, dir);
                Reload(Path.GetFileName(dir));
            } catch (Exception ex) { MessageBox.Show(this, ex.Message, Text); }
            finally { if (Directory.Exists(staging)) Directory.Delete(staging, true); }
        }
    }

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Launcher());
    }
}
