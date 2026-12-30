# Vibe Coding Mic / 手机语音输入到 Mac

![让你的手机变成你 Vibe Coding 的麦克风 / Turn your phone into a microphone for vibe coding.](docs/workflow.svg)

在 Mac 上点一下目标输入框，长按 iPhone 操作按钮，用语音输入法说出提示词，点「完成」。文字会粘贴到光标处，默认由你确认后再发送。没有操作按钮也可以在「快捷指令」里轻点「输入到 Mac」。

Click a text field on your Mac, hold the Action button on your iPhone, dictate a prompt, then tap **Done**. The text appears at the cursor so you can review it before sending. If your iPhone has no Action button, run **输入到 Mac** (Input to Mac) in Shortcuts.

**免费开源** · 需要跨设备剪贴板。上图为流程示意，实际速度取决于传输方式。

**Free and open source** · Requires clipboard sync between devices. The animation illustrates the workflow. Delivery times vary.

<details>
<summary><b>2.2.4 更新与升级说明 / What’s new and how to upgrade</b></summary>

Mac 接收器会等候稍晚才可读取的正文。若两条传输通道在粘贴前送达同一条输入，接收器会核对内容，只尝试粘贴一次。如果当前窗口是接收器自己，它会提醒你切回目标输入框。此版本未更改 iPhone 快捷指令。

The Mac receiver now waits for clipboard text that becomes available late. When two clipboard services deliver the same input before the paste, the receiver checks that they match and issues a single paste. If the receiver itself has focus, it prompts you to return to your text field. The iPhone shortcut is unchanged.

**从 2.2.3 升级**时，先双击旧目录里的 `关闭接收器.app` 退出程序。仅点「停止接收」会让程序继续运行。获取完整的新版源码，保留隐藏文件 `.public-release`，按下方说明重新构建，再双击新版的 `启动接收器.app`。同一 Mac 用户保留原有配对和偏好设置时，可沿用原快捷指令和自动回车设置。

**Upgrading from 2.2.3?** Quit the old app with `关闭接收器.app`. Clicking **停止接收** only pauses it. Get the complete new source, including the hidden `.public-release` file, rebuild as described below, and double-click the new `启动接收器.app`. If you keep your pairing data and preferences under the same Mac user account, your existing shortcut and Return setting carry over.

</details>

## 用 Vibe Coding 部署 / Deploy with Vibe Coding

首次安装时，把下面任一段提示词交给能在 Mac 上访问文件、运行终端命令的编程助手，例如 Codex。授权和配对由你在设备上完成。日常语音输入无需运行编程助手。

For a first install, paste either prompt below into a coding assistant with access to files and a terminal on your Mac, such as Codex. You grant permissions and pair the devices yourself. You can use the receiver without the assistant once setup is complete.

**中文提示词**

```text
请在这台 Mac 上帮我部署 Vibe Coding Mic。
项目链接 https://github.com/nenglich717-dot/vibe-coding-mic

1. 如果项目还没下载，先获取完整源码。阅读 README，确认项目根目录有 .public-release，检查快捷指令、Swift 编译工具和 Python 3。然后在项目目录运行 bash script/build_and_run.sh --build。遇到系统确认提示时告诉我该点哪里。
2. 确认主应用和启动、关闭接收器的两个入口已生成，再打开「成品/手机输入到 Mac.app」。按 README 带我开启跨设备剪贴板、完成 iPhone 快捷指令配对和 Mac 授权。配对码由我在系统快捷指令安装页填写。不要读取、打印或索取我的配对码。
3. 带我在 Mac 点「开始接收」，保持自动回车关闭。在「文本编辑」的新文档里放好光标，让我用 iPhone 的「输入到 Mac」说一句测试文字并点「完成」。等我确认文字在光标处出现一次。若未收到，按 README 帮我排查。
```

**English prompt**

```text
Help me set up Vibe Coding Mic on this Mac.
Project https://github.com/nenglich717-dot/vibe-coding-mic

1. Get the complete source if I have not downloaded it yet. Read the README, verify that .public-release is in the project root and check for Shortcuts, the Swift compiler and Python 3. Run bash script/build_and_run.sh --build in the project folder. Guide me through any system prompts that need my confirmation.
2. Check that the main app and both receiver launchers were built, then open 成品/手机输入到 Mac.app. Follow the README to guide me through cross-device clipboard setup, iPhone shortcut pairing, and Mac permissions. I will enter the pairing code directly on the Shortcuts setup screen. Do not read, print or ask me for the code.
3. Guide me to click 开始接收 (Start receiving) on the Mac. Leave automatic Return off. Place the cursor in a new TextEdit document, then have me run 输入到 Mac on the iPhone, dictate a test sentence, and tap Done. Wait for me to confirm that the text appeared once at the cursor. If it does not arrive, help me troubleshoot using the README.
```

## 开始前 / Before you begin

- On iPhone, use Apple’s Shortcuts app and your preferred voice keyboard. If needed, add the keyboard in Settings, then touch and hold the globe key at the lower left of the keyboard to switch to it.

  iPhone 使用系统自带的「快捷指令」和你选用的语音输入法。需要时，在系统键盘列表添加输入法，再长按键盘左下角的地球键切换。
- You need a way to sync the clipboard between your iPhone and Mac. A keyboard with cross-device clipboard support may work. Follow its instructions to link your devices. First, copy a short test sentence on your iPhone and paste it on your Mac. Then follow “Try your first input” below to check that the shortcut can deliver text automatically.

  跨设备传输需要一条剪贴板通道。可以尝试带有跨设备剪贴板功能的输入法，按其官方流程关联 iPhone 和 Mac。先手动复制一句测试文字，确认它能在 Mac 上粘贴，再按下方「第一次输入」完成整条链路的测试。
- Your Mac needs Shortcuts, the Swift compiler and Python 3. The 2.2.4 build was verified on an Apple silicon Mac (arm64) running macOS 27.3.1. Intel Macs have not been tested.

  Mac 需要「快捷指令」、Swift 编译工具和 Python 3。2.2.4 已在运行 macOS 27.3.1 的 Apple 芯片 Mac（arm64）上完成构建验证。Intel Mac 尚未测试。

### 兼容性 / Compatibility

The developer tested delivery from iPhone to Mac with Doubao Input Method (豆包输入法), including one successful transfer over 5G. Both devices were signed in to the same Doubao account, linked, and had **超级互传** (cross-device clipboard) enabled. Other keyboards have yet to be tested end to end. A successful manual copy is the first check. Your setup must also deliver the entire text that Shortcuts copies automatically to the Mac system clipboard, preserving it exactly.

开发者用豆包输入法的「超级互传」测试了 iPhone 到 Mac 的流程，包括一次 5G 送达。实测时两端登录同一账号、关联设备并开启互传。其他输入法的端到端流程尚未验证。手动复制成功后，还需要确认所用的方案能把快捷指令自动复制的整段文字原样送到 Mac 的系统剪贴板。[已测试输入法的官方说明](https://shurufa.doubao.com/pc) · [用户协议](https://lf3-cdn-tos.draftstatic.com/obj/ies-hotsoon-draft/wave_ime/ime_privacy_user_agreement.html)

## 在自己的 Mac 上构建 / Build on your Mac

1. Download and unzip the source code, or clone this repository with Git. Put the project folder somewhere you plan to keep it.

   下载并解压本仓库源码，或者用 Git 克隆。把项目文件夹放在打算长期使用的位置。
2. Open Terminal, type `cd ` (including the space), drag the project folder into the Terminal window and press Return.

   打开「终端」，输入 `cd `（含末尾空格），把项目文件夹拖进终端，按回车。
3. Run the command below. If macOS says the developer tools are missing, run `xcode-select --install`, wait for installation to finish, then try again.

   运行以下命令。如果系统提示找不到开发工具，运行 `xcode-select --install`，等安装结束后重试。[苹果命令行工具安装说明](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)

   ```bash
   bash script/build_and_run.sh --build
   ```

The build creates the Mac apps and the **输入到 Mac** shortcut on your computer. It uses Apple’s `shortcuts sign` command in **Anyone** mode. Apple receives a copy of the template with the pairing-code field empty for validation. The first build needs an internet connection. If Shortcuts asks you to sign in or confirm, follow the prompts.

构建会在本机生成 Mac 应用和「输入到 Mac」快捷指令。脚本使用苹果的 `shortcuts sign` 以「任何人」模式签名，苹果会收到一份配对码留空的模板进行验证。首次构建需联网，若「快捷指令」提示登录或确认，请按系统提示完成。[苹果快捷指令签名说明](https://support.apple.com/zh-cn/guide/shortcuts/-apdf01f8c054/ios)

Open the following files from the project folder after the build. If you move the folder later, keep these files in the same positions relative to one another.

构建完成后，从项目文件夹打开以下入口。移动项目时，保留它们的相对位置。

| Locally built file / 本机生成的文件 | Purpose / 用途 |
| --- | --- |
| `成品/手机输入到 Mac.app` | Pair the iPhone, grant Accessibility permission, check status and configure the Return key.<br>首次配对、允许辅助功能、查看状态和调整回车行为 |
| `启动接收器.app` | Start the receiver. Double-click it after logging back in to your Mac or restarting.<br>开始接收。重新登录或重启 Mac 后双击它 |
| `关闭接收器.app` | Quit the receiver when you’re done.<br>退出接收器，结束此次使用 |

## 首次配对 / Pair your iPhone

1. On your Mac, double-click `成品/手机输入到 Mac.app`. Click **添加 iPhone 快捷指令…** (Add iPhone shortcut), then **复制配对码并继续** (Copy pairing code and continue). When Shortcuts opens the setup page, paste this Mac’s 64-character pairing code into the setup question. The receiver copies the code locally. If it is still running after 90 seconds and the clipboard has not changed, it clears that copy. Click the button again if you need another copy.

   在 Mac 双击 `成品/手机输入到 Mac.app`。点「添加 iPhone 快捷指令…」→「复制配对码并继续」。苹果「快捷指令」打开安装页后，把这台 Mac 的 64 位配对码粘贴到首次设置问题里。配对码仅复制到 Mac 本机。约 90 秒后，如果接收器仍在运行且剪贴板没有变化，它会清除这次复制。需要时可以重新复制。
2. Choose one way to add **输入到 Mac** to your iPhone.

   任选一种方式，把「输入到 Mac」添加到自己的 iPhone。
   - **Sync through iCloud.** Finish adding the shortcut on the Mac. Use the same Apple Account on both devices. On the Mac, open Shortcuts → Settings → General and enable **iCloud Sync**. On iPhone, search Settings for Shortcuts and enable **iCloud Sync** there too. Wait for **输入到 Mac** to appear in the iPhone’s shortcuts list.

     **通过 iCloud 同步**。在 Mac 的安装页完成添加。两端使用同一 Apple 账户，Mac 在「快捷指令 → 设置 → 通用」打开「iCloud 同步」，iPhone 在系统设置中搜索「快捷指令」，也打开「iCloud 同步」。等手机的快捷指令列表里出现「输入到 Mac」。[Mac 同步说明](https://support.apple.com/zh-cn/guide/shortcuts-mac/apdb3a4240b0/mac) · [iPhone 同步说明](https://support.apple.com/zh-hans/guide/shortcuts/apdb3a4240b0/ios)
   - **Import directly on iPhone.** In Finder, right-click `成品/手机输入到 Mac.app`, choose **Show Package Contents** and open `Contents/Resources`. AirDrop `输入到 Mac.shortcut` to your iPhone and open it there. Enter the pairing code shown in the field you filled in on the Mac, then finish adding the shortcut. To share the shortcut with someone else, use the blank template from your local build.

     **在 iPhone 单独导入**。在访达中右键点 `成品/手机输入到 Mac.app`，选择「显示包内容」，进入 `Contents/Resources`。将其中的 `输入到 Mac.shortcut` 隔空投送到自己的 iPhone，在手机上打开。从 Mac 安装页已经填好的字段读取配对码，填入手机的首次设置问题，再完成添加。与别人分享时请使用本机构建的空白模板。
3. On iPhone, open Settings → Action Button, choose **Shortcut**, then select **输入到 Mac** by name. With the iPhone unlocked, hold the Action button. The system input dialog should appear with **Cancel** (取消) and **Done** (完成).

   在 iPhone 打开「设置 → 操作按钮」，选择「快捷指令」，再选择具体的「输入到 Mac」。先解锁手机并长按操作按钮，应看到带「取消」和「完成」的系统输入框。[苹果操作按钮指南](https://support.apple.com/zh-cn/guide/iphone/iphe89d61d66/ios)

If your Shortcuts library already contains a shortcut with the same name, rename the old one before importing the new version. Then assign the Action button to the one you intend to use.

如果「快捷指令」库已有一条同名指令，先为旧指令改名，再导入新版，最后把操作按钮绑到想用的那一条。

## 第一次输入 / Try your first input

1. In the Mac receiver, click **开始接收** (Start receiving). On first use, click **允许辅助功能…** (Allow Accessibility) and enable **手机输入到 Mac** under System Settings → Privacy & Security → Accessibility. If macOS asks about clipboard access, allow the receiver to read it. When you see **正在接收** (Receiving), switch back to the app where you want the text.

   Mac 接收器点「开始接收」。首次使用时点「允许辅助功能…」，在「系统设置 → 隐私与安全性 → 辅助功能」允许**手机输入到 Mac**控制电脑。若 macOS 询问能否读取剪贴板，允许该接收器读取。看到「正在接收」后切回目标应用。
2. Open TextEdit on your Mac and click in a blank document so the cursor is visible. On iPhone, run **输入到 Mac**, tap the microphone key on your keyboard and say a short test sentence, such as “This is my first input from my phone.”

   打开 Mac 的「文本编辑」，点进一份空白文档，保持光标在里面。在 iPhone 调出「输入到 Mac」，点键盘上的语音键，说「这是我的第一次手机输入」。
3. Check the transcription, then tap **Done** on the right. The text should appear unchanged in your Mac document. Tapping **Cancel** or submitting only whitespace ends the run. For everyday use, click in a regular text field in your browser, editor or chat app.

   看到转写正确后，点右侧的「完成」。文字应原样出现在 Mac 文档里。点「取消」或只输入空白会结束本次输入。平时可把光标放到浏览器、编辑器或聊天应用的普通文本框。

If you want the Mac to press Return after pasting, select **确认已粘贴后自动按回车（可能发送消息）** (Press Return after a confirmed paste, which may send a message). The receiver presses Return once, only after confirming that the text reached the original field. Return may send a message in a chat app or insert a new line in a document. If the receiver cannot verify the paste, check the text and press Return yourself.

需要接着按回车时，在 Mac 接收器里勾选「确认已粘贴后自动按回车（可能发送消息）」。只有接收器确认文字已写进原来的输入框，才会按一次回车。这个键在聊天应用里可能会发送，在文档里通常会换行。遇到无法验证写入的输入框，请自行检查文字并按回车。

After receiving a valid input, the receiver briefly shows the approximate time from iPhone to Mac and the time spent processing it on the Mac. The first estimate depends on both clocks and includes any wait for clipboard text. If that wait reaches 250 ms, the status shows it separately as **等正文**. Only timing and delivery results appear in the status.

收到有效输入后，接收器会短暂显示「传到 Mac」的估计耗时和「Mac 处理」耗时。前者受两端时钟差影响，包含等待剪贴板正文可读的时间。等待达到 250 毫秒时，状态会单独标出「等正文」的耗时。状态只显示耗时和处理结果，不保存输入正文。

**Using 5G away from your Mac.** Keep the Mac online, awake and unlocked, with the receiver running and the cursor in the intended text field. Your clipboard service must support transfers over cellular. To check, put the iPhone on cellular data, copy one test sentence manually, then send a different one with the shortcut. When the devices are nearby, Apple’s Universal Clipboard may handle the transfer. Test the connection away from the local network before relying on it. The tested setup requires neither Tailscale nor a self-hosted server.

**用 5G 在外面输入**时，Mac 需保持联网、唤醒、解锁，接收器开启，光标留在目标位置。你的跨设备剪贴板方案也需要能在蜂窝网络下传输。验证时让 iPhone 使用蜂窝网络，先手动复制一句，再用快捷指令发另一句。桌旁使用也可能由苹果「通用剪贴板」传递，出门前请在外网单独验证。已实测的方案无需 Tailscale 或自行部署服务器。[苹果通用剪贴板说明](https://support.apple.com/zh-cn/102430)

## 遇到问题 / Troubleshooting

- **No window appears when I double-click 启动接收器 (Start Receiver).** The receiver runs in the menu bar. Click the phone icon and choose 手机输入到 Mac… to check its status. If the icon is missing, open the main app directly and check that the launcher and the 成品 folder are in the same directory.

  **双击「启动接收器」后没有窗口** 它会在菜单栏运行。点菜单栏的手机图标，打开「手机输入到 Mac…」查看状态。若没有图标，直接打开项目内的主应用，确认启动入口与「成品」文件夹在同一层。

- **Holding the Action button only shows a running indicator.** Unlock your iPhone and run 输入到 Mac directly in Shortcuts. If the text prompt appears, check the Action button settings. Under Shortcuts, select the specific shortcut 输入到 Mac. If the phone is locked, look at it until Face ID opens the padlock at the top of the screen, then hold the button again. Swipe up to the Home Screen if needed. iOS controls when the keyboard can appear on the Lock Screen.

  **长按只看见运行图标** 先在解锁后的 iPhone「快捷指令」里直接运行「输入到 Mac」。能弹窗就重新检查操作按钮绑定。只有「快捷指令」分类还不够，要选中具体的「输入到 Mac」。若完全锁定，先看一眼手机，让面容 ID 打开顶部的小锁，再长按。必要时上滑进入主屏。系统决定何时允许锁屏键盘出现。[苹果解锁说明](https://support.apple.com/zh-cn/guide/iphone/iph5a0b5b9c5/ios)

- **Dictation works, but nothing arrives on my Mac.** Check the receiver window on your Mac. Confirm that your cross-device clipboard is enabled and the two devices are linked, then try copying some text manually under the same network conditions. If that reaches the Mac but tapping Done does nothing, check whether your clipboard service transfers text copied automatically by Shortcuts, whether 输入到 Mac is paired with this Mac, and whether the text arrives within 60 seconds.

  **能说话，Mac 没收到** 看 Mac 接收器窗口的状态。先确认跨设备剪贴板已开启、两台设备已关联，然后在相同网络条件下测试手动复制。手动能到但按「完成」无反应，再检查你的方案能否传输快捷指令自动复制的内容、「输入到 Mac」是否配对到当前 Mac，以及是否在 60 秒内送达。

- **The Mac receives the text, but the target field stays empty.** Check the receiver’s Accessibility and clipboard read permissions. Click a regular text field and try again. The receiver skips password fields and common terminal apps, and requires the Mac to be unlocked. Switching windows or copying something else during delivery can cancel the paste.

  **Mac 收到了，但目标里没文字** 检查「辅助功能」和剪贴板读取权限，点回普通输入框再试。屏幕锁定、受保护的密码框、常见终端窗口不接受此操作。使用中切换窗口或重新复制也可能取消本次粘贴。

- **My iPhone keeps showing “Pasted from Shortcuts.”** This system banner appears when another app reads the clipboard after Shortcuts has written to it. Check the receiver window on your Mac to see whether the text arrived. If the banner appears before you tap Done, wait more than 60 seconds after the previous input without copying anything else. Open the same prompt, dictate a sentence, and tap Cancel to compare. If iOS shows a permission prompt with buttons, denying clipboard access may prevent the transfer.

  **iPhone 反复显示「粘贴自：快捷指令」** 这条系统横幅表示另一个 App 读取了快捷指令写过的剪贴板。要确认是否送达，请看 Mac 接收器窗口。若在点「完成」之前出现，等上次输入超过 60 秒，期间不复制，再打开同一浮窗说一句并点「取消」作对照。若显示的是带按钮的授权询问，拒绝读取可能影响互传。[Apple 剪贴板说明](https://developer.apple.com/documentation/uikit/uipasteboard/)

- **Dictation stops or the iPhone input area turns white.** Copying or cutting on the Mac during dictation has interrupted input in some tests, even with the receiver closed. Try waiting until the text appears on the Mac before copying again. The cause is still under investigation.

  **iPhone 语音中断或输入框变白** 在部分测试中，说话时在 Mac 上复制或剪切会打断手机输入。退出 Mac 接收器后也出现过这一现象，原因尚未确认。可以先等文字出现在 Mac 上，再执行其他复制或剪切操作。

When reporting a problem in Issues, include the OS version on each device, whether you used Wi-Fi or cellular data, whether the problem occurred before or after tapping Done, and the status you saw when sending a harmless test phrase. Leave out your pairing code and any personal text.

在本仓库的 Issues 反馈问题时，请给出两端的系统版本、使用的是 Wi‑Fi 还是蜂窝网络、问题发生在点「完成」之前还是之后，以及用无敏感内容的测试句观察到的状态。请省略配对码和个人输入正文。

## 文字与权限 / Text handling and permissions

Your chosen keyboard transcribes your speech. The shortcut adds a timestamp, a random number, and a verification value derived from the pairing key. It writes the result to the iPhone clipboard, and your cross-device clipboard transfers it to the Mac. While running, the receiver reads new plain-text clipboard entries locally to check whether they came from the paired shortcut. It skips ordinary copies and only pastes entries that pass verification, arrive before expiry, and have not already been processed. The project is free. The receiver and shortcut require no model setup, API key, or subscription. Your keyboard, clipboard service, and their settings determine whether transcription happens on the device and whether the transfer passes through a server.

语音由所选输入法转成文字。快捷指令对文字附加时间、随机编号和配对校验值，然后写入 iPhone 的系统剪贴板，由跨设备剪贴板传到 Mac。接收器开启时会在 Mac 本机读取新出现的普通文本剪贴板条目，判断是否来自已配对的快捷指令。普通复制会被跳过。只有通过校验、未过期且未重复的文字才会粘贴。项目免费，接收器和快捷指令无需配置模型、API Key 或订阅。语音是否在本机识别、互传是否经过服务器，取决于你使用的输入法、传输方式和相应设置。

Pairing verifies where the text came from. The text itself remains readable on the clipboard, so a manual paste may include four header lines before your text. The iPhone sets the clipboard item to expire after 60 seconds. After pasting, the Mac receiver clears the temporary item it created. The project stores only pairing information and preferences. It does not save your text to iCloud Drive, a delivery history, or a log. iCloud can sync the paired shortcut’s configuration. Your keyboard, clipboard history tools, and the destination app each manage their own copies, which can outlast the 60-second expiry.

配对校验用于验证来源，剪贴板中的原文仍可读。手动粘贴时有可能看到正文前面的四行标记。手机给本次复制设置 60 秒有效期，Mac 粘贴后会清理自己创建的临时条目。项目只保留配对和使用设置，正文不会作为 iCloud 云盘文件、接收历史或正文日志保存。iCloud 可同步已配对的快捷指令配置。输入法、剪贴板历史工具和目标应用各自管理它们已取得的副本，60 秒到期不会删除这些副本。

## 开发者 / Developer

Developed and maintained by [@nenglich717-dot](https://github.com/nenglich717-dot). Use Issues to report bugs or suggest improvements. The project’s source code is available under the [MIT License](LICENSE). Third-party apps, names, and services remain subject to their respective owners’ rights and terms.

由 [@nenglich717-dot](https://github.com/nenglich717-dot) 开发和维护。欢迎用 Issues 报告问题或提出改进。项目源码按 [MIT 许可证](LICENSE) 开源，第三方应用、名称与服务仍由其各自的权利人和条款管理。

Vibe Coding Mic is an independent project. Third-party product names identify the software used or tested with it. Install third-party apps from their official sources and follow their terms of use.

Vibe Coding Mic 是独立项目，文中的第三方产品名称用于说明使用环境或测试范围。请从官方渠道安装第三方应用，并按各自的条款使用。
