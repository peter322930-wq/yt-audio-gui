# YouTube 轉音檔 (yt-audio-gui)

一個很小的 Windows 小工具。
把 YouTube 連結貼進去，按一下，就變成 mp3 或 m4a。

![畫面](preview.png)

我自己做網頁遊戲的時候加了「可以放自己的音樂」的功能，然後發現我手上根本沒有音樂檔。
網路上那些轉檔網站廣告又多、又不知道安不安全，所以乾脆做一個在自己電腦上跑的。

我是大學生，不會寫程式，這個是用 vibe coding（Claude）做的。

## 怎麼用

1. 按右上角綠色的 Code，選 Download ZIP，解壓縮到你喜歡的地方。
2. 點兩下 `start.bat`。
3. 第一次開會問你要不要下載 yt-dlp 和 ffmpeg（加起來大概 230 MB），按「是」等它跑完。只有第一次要等。
4. 把 YouTube 連結貼進去（或直接拖進視窗），按「開始轉換」。
5. 轉好的檔案在 `音樂\YT音檔`，按「開啟音檔資料夾」就會打開。

一次可以貼很多個連結，一行一個。
如果剪貼簿裡剛好有 YouTube 連結，打開的時候會自動幫你貼好。

Windows 可能會跳一個「不明發行者」的警告，因為這是從網路下載的 bat 檔。程式碼就這一個 `yt_audio.ps1`，不放心可以先打開看。

## 其他按鈕

- 格式：mp3 最通用，m4a 檔案比較小。
- 連結是播放清單時整份都轉：沒勾的話只轉你貼的那一支。
- 更新工具：YouTube 常常改東西，哪天突然轉不了，先按這顆再試。

## 需要什麼

- Windows 10 或 11（用的是內建的 PowerShell，不用另外裝東西）。
- yt-dlp 和 ffmpeg。電腦上本來就有裝的話會直接用，沒有才會下載到這個資料夾的 `bin\` 裡面。
- 有裝 [Deno](https://deno.com/) 或 Node.js 的話，yt-dlp 抓 YouTube 會比較穩。沒裝也能用，我測過可以。

想自己放的話，把 `yt-dlp.exe`、`ffmpeg.exe`、`ffprobe.exe` 丟進 `bin\` 就好。

## 它做了什麼

其實就是幫你下這個指令，然後把進度顯示成中文：

```
yt-dlp -x --audio-format mp3 --audio-quality 0 <連結>
```

所有事情都在你自己的電腦上做，不會把東西傳到別的地方。
會連網的只有兩個時候：跟 YouTube 拿影片，還有第一次從 GitHub 下載 yt-dlp（[yt-dlp/yt-dlp](https://github.com/yt-dlp/yt-dlp)，下載完會對官方的檢查碼）和 ffmpeg（[yt-dlp/FFmpeg-Builds](https://github.com/yt-dlp/FFmpeg-Builds)）。

## 轉不了的時候

- 先按「更新工具」。
- 有年齡限制、要登入才能看的影片轉不了。
- 還是不行的話開 issue，把視窗下面那格的訊息貼給我。

## 請注意

請只轉你有權利使用的內容，例如自己的影片、創用 CC 或作者允許下載的音樂。
轉下來自己聽通常沒事，但拿去直播、放進影片、再上傳，就可能有版權問題，這個要自己負責。
這個工具和 YouTube 官方沒有關係。

## 授權

MIT。
yt-dlp 和 ffmpeg 是別人的專案，各有各的授權，這個 repo 裡沒有放它們的檔案。

---

## English

A tiny Windows tool. Paste a YouTube link, click once, get an mp3 or m4a.

I made it because I added a "play your own music" option to my web game and then noticed I had no music files. The online converter sites are full of ads, so I wanted something that runs on my own PC.

I'm a university student and I can't code. This is vibe coded with Claude.

How to use:

1. Download ZIP and unzip it.
2. Double-click `start.bat`.
3. On first run it asks to download yt-dlp and ffmpeg (about 230 MB total) into the `bin\` folder. Say yes and wait.
4. Paste a YouTube link (or drag it in) and click the big button.
5. Files go to `Music\YT音檔`.

The window is in Traditional Chinese. The buttons are, left to right: start converting, open the output folder, update yt-dlp.

Everything runs on your own computer. Please only convert stuff you have the right to use.

MIT License.
