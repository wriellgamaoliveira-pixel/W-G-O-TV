Add-Type -AssemblyName System.Windows.Forms
$ErrorActionPreference = 'Stop'

$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Title = 'Selecione o vídeo para preparar para o W-G-O TV'
$dialog.Filter = 'Vídeos|*.mp4;*.mkv;*.mov;*.avi;*.ts;*.m4v;*.webm|Todos os arquivos|*.*'
$dialog.Multiselect = $false
if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }

$ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
if (-not $ffmpeg) {
    [System.Windows.Forms.MessageBox]::Show('Não encontrei o FFmpeg. Instale o FFmpeg e adicione ffmpeg.exe ao PATH do Windows. Depois execute este arquivo novamente.', 'W-G-O TV')
    exit 1
}

$source = $dialog.FileName
$title = [System.IO.Path]::GetFileNameWithoutExtension($source)
$slug = ($title.ToLowerInvariant() -replace '[^a-z0-9]+','-').Trim('-')
if ([string]::IsNullOrWhiteSpace($slug)) { $slug = 'video-' + (Get-Date -Format 'yyyyMMdd-HHmmss') }
$outDir = Join-Path ([Environment]::GetFolderPath('Desktop')) ('WGO-TV-' + $slug)
$mediaDir = Join-Path $outDir ('media\' + $slug)
if (Test-Path $outDir) { $outDir = $outDir + '-' + (Get-Date -Format 'HHmmss'); $mediaDir = Join-Path $outDir ('media\' + $slug) }
New-Item -ItemType Directory -Path $mediaDir -Force | Out-Null

$manifest = Join-Path $mediaDir 'episode.m3u8'
$segments = Join-Path $mediaDir 'segment_%03d.ts'
$arguments = @(
    '-hide_banner','-y','-i',$source,
    '-map','0:v:0','-map','0:a:0?',
    '-vf','scale=-2:480',
    '-c:v','libx264','-preset','ultrafast','-b:v','420k','-maxrate','500k','-bufsize','840k',
    '-g','60','-keyint_min','60','-sc_threshold','0',
    '-c:a','aac','-b:a','96k',
    '-f','hls','-hls_time','6','-hls_playlist_type','vod',
    '-hls_segment_filename',$segments,$manifest
)
& $ffmpeg.Source @arguments
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $manifest)) {
    [System.Windows.Forms.MessageBox]::Show('A conversão falhou. Confira se o FFmpeg está instalado e se o vídeo abre no computador.', 'W-G-O TV')
    exit 1
}

$stream = 'https://wriellgamaoliveira-pixel.github.io/W-G-O-TV/media/' + $slug + '/episode.m3u8'
$entry = Join-Path $outDir 'item-da-playlist.m3u'
@(
    '#EXTINF:-1 tvg-name="' + $title.Replace('"','') + '" tvg-logo="" group-title="Vídeos",' + $title.Replace('"',''),
    $stream
) | Set-Content -Path $entry -Encoding UTF8

$instructions = @"
W-G-O TV — pacote de publicação
Título: $title
Stream HLS: $stream

Envie este ZIP na conversa do W-G-O TV para publicar os segmentos no repositório.
O arquivo item-da-playlist.m3u contém a entrada que será acrescentada à playlist.
"@
Set-Content -Path (Join-Path $outDir 'LEIA-ME.txt') -Value $instructions -Encoding UTF8

$zipPath = Join-Path ([Environment]::GetFolderPath('Desktop')) ('WGO-TV-' + $slug + '.zip')
if (Test-Path $zipPath) { $zipPath = Join-Path ([Environment]::GetFolderPath('Desktop')) ('WGO-TV-' + $slug + '-' + (Get-Date -Format 'HHmmss') + '.zip') }
Compress-Archive -Path (Join-Path $outDir '*') -DestinationPath $zipPath -CompressionLevel NoCompression
[System.Windows.Forms.MessageBox]::Show(('Pronto! O pacote foi salvo na Área de Trabalho:' + [Environment]::NewLine + $zipPath + [Environment]::NewLine + [Environment]::NewLine + 'Anexe esse ZIP na conversa para eu publicar.'), 'W-G-O TV')
