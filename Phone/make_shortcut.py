"""Build the public shortcut template. The pairing key is entered on import."""
import argparse
import plistlib
from pathlib import Path
from uuid import UUID, uuid5


TITLE = "输入到 Mac"
NAMESPACE = UUID("3a13d83a-8f18-4590-9442-e0095b77bb63")


def identifier(label):
    return str(uuid5(NAMESPACE, label)).upper()


def text_tokens(*parts):
    """Make one Shortcuts text field. Its attachment positions are UTF-16 offsets."""
    value = ""
    attachments = {}
    for part in parts:
        if isinstance(part, str):
            value += part
        else:
            offset = len(value.encode("utf-16-le")) // 2
            attachments[f"{{{offset}, 1}}"] = part
            value += "\ufffc"
    field = {"string": value}
    if attachments:
        field["attachmentsByRange"] = attachments
    return {"WFSerializationType": "WFTextTokenString", "Value": field}


def attachment(output):
    return {"WFSerializationType": "WFTextTokenAttachment", "Value": output}


def build_shortcut():
    actions = []

    def add(kind, label=None, **parameters):
        if label:
            parameters.update(UUID=identifier(label), CustomOutputName=label)
        actions.append({"WFWorkflowActionIdentifier": f"is.workflow.actions.{kind}",
                        "WFWorkflowActionParameters": parameters})
        if label:
            return {"Type": "ActionOutput", "OutputName": label, "OutputUUID": parameters["UUID"]}

    def begin_if_present(output, label):
        group = identifier(label)
        add("conditional", GroupingIdentifier=group, WFControlFlowMode=0, WFCondition=100,
            WFInput={"Type": "Variable", "Variable": attachment(output)})
        return group

    def lower_hex_digest(value, label):
        digest = add("hash", label + "摘要", WFInput=attachment(value), WFHashType="SHA256")
        return add("text.changecase", label, text=attachment(digest), WFCaseType="lowercase")

    # The intended Mac fills this one Text field through the standard import question.
    # Keeping the exported value empty also keeps signing independent of a user's key.
    key = add("gettext", "Mac 配对码", WFTextActionText="")
    valid_key = add("text.match", "有效配对码", WFMatchTextPattern=r"\A[0-9a-fA-F]{64}\z",
                    text=text_tokens(key))
    paired = begin_if_present(valid_key, "已配对")

    draft = add("ask", "原文", WFAskActionPrompt="用豆包输入法说话，点「完成」",
                WFInputType="Text", WFAllowsMultilineText=True)
    trimmed = add("text.trimwhitespace", "用于判断空白", WFInput=text_tokens(draft))
    has_text = begin_if_present(trimmed, "有输入")

    now = add("date", "完成时间", WFDateActionMode="Current Date")
    stamp = add("format.date", "时间戳", WFDate=text_tokens(now), WFDateFormatStyle="ISO 8601",
                WFISO8601IncludeTime=True)
    random_number = add("number.random", "随机整数", WFRandomNumberMinimum=0,
                        WFRandomNumberMaximum=2147483647)
    # Render the locale-dependent integer once. Both the digest and header use that exact string.
    nonce = add("gettext", "随机编号", WFTextActionText=text_tokens(random_number))
    preimage = add("gettext", "原文校验输入", WFTextActionText=text_tokens(stamp, "\n", nonce, "\n", draft))
    inner = lower_hex_digest(preimage, "原文校验")
    key_lower = add("text.changecase", "标准配对码", text=attachment(key), WFCaseType="lowercase")
    check_input = add("gettext", "配对校验输入", WFTextActionText=text_tokens(inner, "|", key_lower))
    check = lower_hex_digest(check_input, "配对校验")
    envelope = add("gettext", "待复制内容",
                   WFTextActionText=text_tokens("MRIN/1\n", stamp, "\n", nonce, "\n", check, "\n", draft))
    expires = add("adjustdate", "剪贴板到期时间", WFDate=text_tokens(now), WFAdjustOperation="Add",
                  WFDuration={"WFSerializationType": "WFQuantityFieldValue",
                              "Value": {"Magnitude": 60, "Unit": "sec"}})
    add("setclipboard", WFInput=attachment(envelope), WFLocalOnly=False, WFExpirationDate=text_tokens(expires))
    add("conditional", GroupingIdentifier=has_text, WFControlFlowMode=2)
    add("conditional", GroupingIdentifier=paired, WFControlFlowMode=2)
    add("nothing")

    return {
        "WFWorkflowName": TITLE,
        "WFWorkflowIcon": {"WFWorkflowIconStartColor": 2071128575, "WFWorkflowIconGlyphNumber": 61440},
        "WFWorkflowClientVersion": "3030.0.4",
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowActions": actions,
        "WFWorkflowImportQuestions": [{"Category": "Parameter", "ActionIndex": 0,
                                       "ParameterKey": "WFTextActionText", "DefaultValue": "",
                                       "Text": "输入这台 Mac 的 64 位配对码（仅首次设置）"}],
        "WFWorkflowTypes": [],
        "WFQuickActionSurfaces": [],
        "WFWorkflowInputContentItemClasses": [],
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowHasOutputFallback": False,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", type=Path,
                        default=Path(__file__).with_name(TITLE + ".unsigned.shortcut"))
    args = parser.parse_args()
    args.output.write_bytes(plistlib.dumps(build_shortcut(), fmt=plistlib.FMT_BINARY, sort_keys=False))
