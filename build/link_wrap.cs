using System;
using System.Diagnostics;
using System.IO;
using System.Text;

/// <summary>
/// Linker shim for the Android cross-build. rustc hands the linker a response file
/// (@...\linker-arguments) whose rlib paths are spelled with the real (CJK)
/// work-tree name; ld.lld cannot open those on Windows. This shim rewrites the
/// work-tree prefix to its 8.3 ASCII short form both in direct arguments and inside
/// any @response file, then drives the NDK clang driver like the bundled
/// aarch64-linux-android28-clang.cmd does.
/// </summary>
static class LinkWrap
{
    const string LongRoot = @"D:\ZCode work\D DSH work zkbuild原来改动的版本\v0163";
    const string ShortRoot = @"D:\ZCODEW~1\DDSHWO~1\v0163";
    const string Clang = @"D:\ZCODEW~1\DDSHWO~1\v0163\ndkroot\android-ndk-r27c\toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe";
    // Explicit ASCII resource dir: without it clang resolves its resource directory to the
    // long CJK spelling of the work tree, and the spaces in that path break the ld.lld
    // response file clang writes for long command lines (-L path gets split, -lunwind fails).
    const string ResourceDir = @"D:\ZCODEW~1\DDSHWO~1\v0163\ndkroot\android-ndk-r27c\toolchains\llvm\prebuilt\windows-x86_64\lib\clang\18";

    static string Quote(string value)
    {
        if (value.Length == 0)
        {
            return "\"\"";
        }
        if (value.IndexOfAny(new[] { ' ', '\t', '"' }) < 0)
        {
            return value;
        }
        return "\"" + value.Replace("\"", "\\\"") + "\"";
    }

    static int Main(string[] args)
    {
        string target = Environment.GetEnvironmentVariable("ZAKO_LINK_TARGET") ?? "";
        if (target.Length == 0)
        {
            Console.Error.WriteLine("ZAKO_LINK_TARGET is not set");
            return 2;
        }
        string longSlash = LongRoot.Replace("\\", "/");
        string shortSlash = ShortRoot.Replace("\\", "/");

        // rustc escapes backslashes and spaces inside its response file arguments.
        string longEsc = LongRoot.Replace("\\", "\\\\").Replace(" ", "\\ ");
        string shortEsc = ShortRoot.Replace("\\", "\\\\").Replace(" ", "\\ ");
        string longSlashEsc = longSlash.Replace(" ", "\\ ");
        string shortSlashEsc = shortSlash;

        var command = new StringBuilder();
        command.Append("--target=").Append(target);
        command.Append(" -resource-dir=").Append(ResourceDir);
        if (Environment.GetEnvironmentVariable("ZAKO_LINK_VERBOSE") != null)
        {
            command.Append(" -v");
        }
        foreach (string arg in args)
        {
            string a = arg;
            if (a.StartsWith("@") && a.Length > 1 && File.Exists(a.Substring(1)))
            {
                // Rewrite the response file into an ASCII temporary copy.
                string text = File.ReadAllText(a.Substring(1), Encoding.UTF8);
                text = text.Replace(longEsc, shortEsc).Replace(longSlashEsc, shortSlashEsc);
                string temp = Path.Combine(Path.GetTempPath(), "zako-link-" + Guid.NewGuid().ToString("N") + ".rsp");
                File.WriteAllText(temp, text, new UTF8Encoding(false));
                a = "@" + temp;
            }
            else
            {
                a = a.Replace(LongRoot, ShortRoot).Replace(longSlash, shortSlash);
            }
            command.Append(' ').Append(Quote(a));
        }

        var info = new ProcessStartInfo
        {
            FileName = Clang,
            Arguments = command.ToString(),
            UseShellExecute = false,
        };
        var proc = new Process { StartInfo = info };
        proc.Start();
        proc.WaitForExit();
        return proc.ExitCode;
    }
}
