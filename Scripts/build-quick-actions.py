from pathlib import Path
import plistlib
import uuid


PROJECT = Path(__file__).resolve().parent.parent
APP_INFO = plistlib.loads((PROJECT / "Sources/App/Info.plist").read_bytes())
PACKAGE = PROJECT / "dist" / f"{APP_INFO['CFBundleDisplayName']}-快速操作"
FORMATS = {
    "txt": "新建空白 .txt",
    "md": "新建空白 .md",
    "csv": "新建空白 .csv",
    "json": "新建空白 .json",
    "yaml": "新建空白 .yaml",
    "custom": "新建空白文件（自定义）",
}
FINDER = "com.apple.finder"
FINDER_PATH = "/System/Library/CoreServices/Finder.app"
ACTION_PATH = Path("/System/Library/Automator/Run Shell Script.action")
ACTION_INFO = plistlib.loads((ACTION_PATH / "Contents/Info.plist").read_bytes())
FILE_SYSTEM_OBJECT = "com.apple.Automator.fileSystemObject"
NO_OUTPUT = "com.apple.Automator.nothing"


def action_identifier(mode, field):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"urn:finder-empty-file:{mode}:{field}")).upper()


def action_definition(mode, perl):
    script = f"exec /usr/bin/perl - {mode} \"$@\" <<'PERL'\n{perl}\nPERL\n"
    parameters = {
        "COMMAND_STRING": script,
        "CheckedForUserDefaultShell": True,
        "inputMethod": 1,
        "shell": "/bin/bash",
        "source": "",
    }
    arguments = {}
    defaults = ACTION_INFO["AMDefaultParameters"]
    for index, (name, value) in enumerate(defaults.items()):
        arguments[str(index)] = {
            "default value": value,
            "name": name,
            "required": "0",
            "type": "0",
            "uuid": str(index),
        }
    return {
        "AMAccepts": ACTION_INFO["AMAccepts"],
        "AMActionVersion": ACTION_INFO["CFBundleVersion"],
        "AMApplication": ["Automator"],
        "AMParameterProperties": {name: {} for name in parameters},
        "AMProvides": ACTION_INFO["AMProvides"],
        "ActionBundlePath": str(ACTION_PATH),
        "ActionName": ACTION_INFO["AMName"],
        "ActionParameters": parameters,
        "BundleIdentifier": ACTION_INFO["CFBundleIdentifier"],
        "CFBundleVersion": ACTION_INFO["CFBundleVersion"],
        "CanShowSelectedItemsWhenRun": False,
        "CanShowWhenRun": True,
        "Category": [ACTION_INFO["AMCategory"]],
        "Class Name": ACTION_INFO["NSPrincipalClass"],
        "InputUUID": action_identifier(mode, "input"),
        "Keywords": ACTION_INFO["AMKeywords"],
        "OutputUUID": action_identifier(mode, "output"),
        "UUID": action_identifier(mode, "action"),
        "UnlocalizedApplications": ["Automator"],
        "arguments": arguments,
        "isViewVisible": True,
        "nibPath": str(ACTION_PATH / "Contents/Resources/Base.lproj/main.nib"),
    }


def write_workflow(mode, title, perl):
    contents = PACKAGE / f"{title}.workflow" / "Contents"
    contents.mkdir(parents=True, exist_ok=True)
    info = {
        "CFBundleIdentifier": f"local.finder-empty-file.{mode}",
        "NSServices": [{
            "NSBackgroundColorName": "background",
            "NSIconName": "NSActionTemplate",
            "NSMenuItem": {"default": title},
            "NSMessage": "runWorkflowAsService",
            "NSRequiredContext": {"NSApplicationIdentifier": FINDER},
            "NSSendFileTypes": ["public.folder"],
        }],
    }
    document = {
        "AMApplicationBuild": "531",
        "AMApplicationVersion": "2.10",
        "AMDocumentVersion": "2",
        "actions": [{"action": action_definition(mode, perl), "isViewVisible": True}],
        "connectors": {},
        "workflowMetaData": {
            "applicationBundleID": FINDER,
            "applicationBundleIDsByPath": {FINDER_PATH: FINDER},
            "applicationPath": FINDER_PATH,
            "applicationPaths": [FINDER_PATH],
            "inputTypeIdentifier": FILE_SYSTEM_OBJECT,
            "outputTypeIdentifier": NO_OUTPUT,
            "presentationMode": 15,
            "processesInput": False,
            "serviceApplicationBundleID": FINDER,
            "serviceApplicationPath": FINDER_PATH,
            "serviceInputTypeIdentifier": FILE_SYSTEM_OBJECT,
            "serviceOutputTypeIdentifier": NO_OUTPUT,
            "serviceProcessesInput": False,
            "systemImageName": "NSActionTemplate",
            "useAutomaticInputType": False,
            "workflowTypeIdentifier": "com.apple.Automator.servicesMenu",
        },
    }
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))
    (contents / "document.wflow").write_bytes(plistlib.dumps(document))


if __name__ == "__main__":
    source = (PROJECT / "Sources/Shared/create-empty-file.pl").read_text(encoding="utf-8").rstrip()
    for format_name, action_title in FORMATS.items():
        write_workflow(format_name, action_title, source)
