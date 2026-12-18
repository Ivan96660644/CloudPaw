"""Optional owner-run Google Sheets mirror. No Google credentials in the shared client."""
import json
import os
import sys
import time
from pathlib import Path

root=Path(os.environ.get("CLOUDPAW_DATA",Path(__file__).parent/"data")).resolve()
scopes=["https://www.googleapis.com/auth/drive.metadata.readonly",
        "https://www.googleapis.com/auth/spreadsheets"]


def private(meta,owner):
    perms=meta.get("permissions",[])
    return (meta.get("shared") is False and meta.get("ownedByMe") is True
            and meta.get("trashed") is False and len(perms)==1
            and perms[0].get("role")=="owner" and perms[0].get("type")=="user"
            and perms[0].get("emailAddress","").casefold()==owner.casefold())


def mirror(session,config):
    import openpyxl
    target=config["sheet"]
    if not target.replace("_","").replace("-","").isalnum():
        raise ValueError("Invalid spreadsheet ID")
    book=openpyxl.load_workbook(root/"CloudPaw.xlsx",read_only=True)
    try:
        data=[{"range":tab+"!A1","values":list(book[tab].values)} for tab in ("工单","投票")]
    finally:
        book.close()
    response=session.get("https://www.googleapis.com/drive/v3/files/"+target,
        params={"fields":"ownedByMe,shared,trashed,permissions(type,role,emailAddress)"},timeout=20)
    response.raise_for_status()
    if not private(response.json(),config["owner"]):
        raise PermissionError("Archive is not exclusive to the configured owner")
    result=session.post("https://sheets.googleapis.com/v4/spreadsheets/"+target+"/values:batchUpdate",
        json={"valueInputOption":"RAW","data":data},timeout=30)
    result.raise_for_status()


def main():
    from google.oauth2.credentials import Credentials
    from google.auth.transport.requests import AuthorizedSession
    from google_auth_oauthlib.flow import InstalledAppFlow
    config=json.loads((root/"private.json").read_text())
    token=root/"google-token.json"
    if "--authorize" in sys.argv:
        creds=InstalledAppFlow.from_client_secrets_file(str(root/"desktop.json"),scopes).run_local_server(port=0,host="127.0.0.1",login_hint=config["owner"])
        token.write_text(creds.to_json())
        token.chmod(0o600)
    session=AuthorizedSession(Credentials.from_authorized_user_file(str(token),scopes))
    previous=None
    while True:
        try:
            current=(root/"CloudPaw.xlsx").stat().st_mtime_ns
            if previous!=current:
                mirror(session,config)
                previous=current
                print("Private archive updated",flush=True)
        except PermissionError:
            raise
        except Exception as err:
            print("Mirror paused:",type(err).__name__,flush=True)
        time.sleep(15)


if __name__=="__main__":
    os.umask(0o077)
    main()
