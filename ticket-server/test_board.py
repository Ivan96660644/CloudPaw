import os
import tempfile
import unittest
from unittest.mock import patch
import openpyxl

directory=tempfile.TemporaryDirectory()
os.environ["CLOUDPAW_DATA"]=directory.name
import server


class TicketTest(unittest.TestCase):
    def test_two_clients(self):
        client=server.app.test_client()
        def call(op,user="a",**kw):
            return client.post("/board",json={"user":user*32,"action":op,**kw})
        self.assertEqual(call("list").status_code,200)
        self.assertEqual(client.get("/archive.xlsx").status_code,404)
        with patch.object(server.time,"time",return_value=1800000000):
            a=call("add",number="INC100",title=" ",note="=1+2",url="https://example.org/100").json["rows"][0]
            self.assertEqual(a["title"],"")
            self.assertEqual(call("add",number="inc100").status_code,409)
            self.assertEqual(call("add",number="INC102",url="javascript:alert()").status_code,400)
        with patch.object(server.time,"time",return_value=1800000010):
            b=call("add","b",number="INC101",title="模拟工单").json["rows"][0]
            self.assertEqual(b["number"],"INC101")
            self.assertEqual(call("vote",ticket=a["id"]).json["rows"][0]["number"],"INC100")
            self.assertEqual(call("vote",ticket=a["id"]).json["rows"][0]["votes"],1)
            self.assertEqual(call("vote","b",ticket=a["id"]).json["rows"][0]["votes"],2)
            self.assertEqual(call("list").json["rows"][0]["voted"],1)
        with patch.object(server.time,"time",return_value=1800000000+server.PERIOD):
            self.assertEqual([r["number"] for r in call("list").json["rows"]],["INC101"])
            self.assertEqual(call("vote","c",ticket=a["id"]).status_code,410)
        for headers in [{"Authorization":"Bearer "+"old-key"},{"Authorization":"Basic YWRtaW46YWRtaW4="}]:
            self.assertEqual(client.get("/archive.xlsx",headers=headers).status_code,404)
        self.assertEqual(server.archive.stat().st_mode & 0o777,0o600)
        book=openpyxl.load_workbook(server.archive)
        self.assertEqual(book["工单"].max_row,3)
        self.assertEqual(book["投票"].max_row,3)
        self.assertEqual(book["工单"]["C3"].data_type,"s")
        self.assertEqual(book["工单"]["G3"].value,2)
        self.assertEqual(book["工单"]["D3"].value,"https://example.org/100")
        book.close()


if __name__=="__main__":
    unittest.main()
