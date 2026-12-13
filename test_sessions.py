import extract_todo as parser
from todo_public import reviewed_events

def offline(*args):
    raise AssertionError("Unexpected model request")

parser.model_events = offline
rows = [f"📍 2030年3月{i}日 10:00–11:00｜Hall {i}" for i in range(1,5)]
for sep in ("\n"," "):
    text = sep.join(["Open Studio"]+rows)
    result = parser.extract(text)
    events = reviewed_events(result)
    assert len(set(e["title"] for e in events)) == 4, events
    assert [e["due_date"] for e in events] == [f"2030-03-0{i}" for i in range(1,5)]
    for i,e in enumerate(result['events'],1):
        assert f"Hall {i}" in str(e) and "10:00" in str(e)
    assert not parser.listed_sessions("Cancelled "+text, None)
    assert not parser.listed_sessions("申请 "+text, None)
print("Schedule tests passed")
