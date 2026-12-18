"""CloudPaw ticket board. Deploy a single instance behind HTTPS with persistent storage."""
import hashlib
import os
import sqlite3
import threading
import time
from contextlib import closing
from pathlib import Path
from urllib.parse import urlsplit

import xlsxwriter
from flask import Flask, abort, jsonify, request

PERIOD = 15 * 86400
app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 24576
root = Path(os.environ.get("CLOUDPAW_DATA", Path(__file__).parent / "data")).resolve()
root.mkdir(parents=True, exist_ok=True, mode=0o700)
lock = threading.Lock()


archive = root / "CloudPaw.xlsx"


def connect():
    db = sqlite3.connect(root / "tickets.sqlite")
    (root / "tickets.sqlite").chmod(0o600)
    db.row_factory = sqlite3.Row
    return db


def rebuild(db):
    temp = root / "building.xlsx"
    with xlsxwriter.Workbook(str(temp), {"strings_to_formulas": False, "strings_to_urls": False}) as book:
        header = book.add_format({"bold": True, "bg_color": "#FFDBE8", "font_color": "#48273A"})
        wrap = book.add_format({"text_wrap": True, "valign": "top"})
        for name, labels, widths, query in [
            ("工单", ["工单号","标题","备注","ITSM 链接","提交时间 UTC","下榜时间 UTC","爆炸票数","提交者代号"],
             [22,35,62,50,22,22,13,22],
             f"""SELECT number,title,note,url,datetime(created,'unixepoch'),
             datetime(created+{PERIOD},'unixepoch'),(SELECT count(*) FROM vote WHERE ticket=t.id),author
             FROM ticket t ORDER BY created DESC"""),
            ("投票", ["工单号","投票者代号","投票时间 UTC"],[22,22,22],
             """SELECT number,voter,datetime(at,'unixepoch') FROM vote JOIN ticket ON ticket.id=vote.ticket ORDER BY at DESC""")]:
            sheet = book.add_worksheet(name)
            sheet.freeze_panes(1,1)
            sheet.write_row(0,0,labels,header)
            for j,width in enumerate(widths):
                sheet.set_column(j,j,width)
            count=0
            for count,row in enumerate(db.execute(query),1):
                sheet.write_row(count,0,list(row),wrap)
            sheet.autofilter(0,0,count,len(labels)-1)
    temp.chmod(0o600)
    os.replace(temp,archive)


with closing(connect()) as db:
    db.executescript("""
        CREATE TABLE IF NOT EXISTS ticket(
          id INTEGER PRIMARY KEY,number TEXT NOT NULL,title TEXT,note TEXT,url TEXT,
          created INTEGER NOT NULL,author TEXT);
        CREATE INDEX IF NOT EXISTS recent ON ticket(created);
        CREATE TABLE IF NOT EXISTS vote(ticket INTEGER,voter TEXT,at INTEGER,PRIMARY KEY(ticket,voter));
    """)
    rebuild(db)


@app.after_request
def no_cache(response):
    response.headers["Cache-Control"]="no-store"
    return response


def field(data,key,limit):
    value=data.get(key,"")
    if not isinstance(value,str) or len(value)>limit or any(ord(c)<32 and c not in "\n\r\t" for c in value):
        abort(400)
    return value.strip()


@app.post("/board")
def board():
    data=request.get_json()
    if not isinstance(data,dict):
        abort(400)
    user=field(data,"user",80)
    if len(user)<16:
        abort(400)
    voter=hashlib.sha256(user.encode()).hexdigest()[:16]
    op=data.get("action")
    with lock, closing(connect()) as db, db:
        now=int(time.time())
        cutoff=now-PERIOD
        if op=="add":
            number=field(data,"number",64)
            title=field(data,"title",100)
            note=field(data,"note",1500)
            url=field(data,"url",2048)
            if not number:
                return jsonify(error="请填写工单号"),400
            if url:
                try:
                    link=urlsplit(url)
                    valid=link.scheme in ("http","https") and link.hostname and not link.username and not link.password and not any(c.isspace() for c in url)
                    _=link.port
                except ValueError:
                    valid=False
                if not valid:
                    return jsonify(error="请填写完整的 HTTP 或 HTTPS 地址"),400
            if db.execute("SELECT 1 FROM ticket WHERE number=? COLLATE NOCASE AND created>?",(number,cutoff)).fetchone():
                return jsonify(error="这张工单已在榜，请直接投票"),409
            db.execute("INSERT INTO ticket(number,title,note,url,created,author) VALUES(?,?,?,?,?,?)",
                       (number,title,note,url,now,voter))
            rebuild(db)
        elif op=="vote":
            ticket=data.get("ticket")
            if type(ticket) is not int or not 0<ticket<2**63:
                abort(400)
            if not db.execute("SELECT 1 FROM ticket WHERE id=? AND created>?",(ticket,cutoff)).fetchone():
                return jsonify(error="这张工单已经下榜"),410
            if db.execute("INSERT OR IGNORE INTO vote VALUES(?,?,?)",(ticket,voter,now)).rowcount:
                rebuild(db)
        elif op!="list":
            abort(400)
        rows=db.execute("""SELECT t.id,number,title,note,url,created,count(v.voter) AS votes,
            coalesce(max(v.voter=?),0) AS voted FROM ticket t LEFT JOIN vote v ON t.id=v.ticket
            WHERE created>? GROUP BY t.id ORDER BY votes DESC,max(v.at) DESC,t.id DESC""",(voter,cutoff))
        return jsonify(rows=[dict(r) for r in rows],now=now)


if __name__=="__main__":
    from waitress import serve
    serve(app,host="127.0.0.1",port=int(os.environ.get("PORT",8765)),max_request_body_size=24576)
