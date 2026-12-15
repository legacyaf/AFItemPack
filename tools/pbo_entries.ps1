# Get-PboEntries <path>: the file names packed in a PBO, read from its header.
# A PBO starts with entries of: a null-terminated name, then five 32-bit numbers. The first entry
# can be the "Vers" block (empty name, packing method 0x56657273) followed by key/value strings up
# to an empty string. The list ends at an entry with an empty name.
function Get-PboEntries([string]$path) {
    $names = New-Object System.Collections.Generic.List[string]
    $fs = [IO.File]::OpenRead($path)
    try {
        $br = New-Object IO.BinaryReader($fs)
        function Read-Str {
            $bytes = New-Object System.Collections.Generic.List[byte]
            while ($true) { $b = $br.ReadByte(); if ($b -eq 0) { break }; $bytes.Add($b) }
            return [Text.Encoding]::UTF8.GetString($bytes.ToArray())
        }
        $first = $true
        while ($true) {
            $name = Read-Str
            $method = $br.ReadUInt32(); [void]$br.ReadUInt32(); [void]$br.ReadUInt32(); [void]$br.ReadUInt32(); [void]$br.ReadUInt32()
            if ($first -and $name -eq '' -and $method -eq 0x56657273) {
                while ((Read-Str) -ne '') { [void](Read-Str) }
                $first = $false
                continue
            }
            $first = $false
            if ($name -eq '') { break }
            $names.Add($name)
        }
    } finally { $fs.Close() }
    return ,$names
}
