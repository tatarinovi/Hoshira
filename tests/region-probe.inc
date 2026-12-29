    TestCase {
        id:dragTest
        when:false
        function editor(item) {
            if (!item) return null;
            if (item.marks !== undefined && item.future !== undefined) return item;
            for (const child of item.children) {
                const found=editor(child);
                if (found) return found;
            }
            return null;
        }
        function marks() {
            const ed=editor(pickerLoader.item);
            return ed ? ed.marks.map(m=>m.tool==="text" ? m.text : m.tool).join(",") + ":" + ed.future.length : "none";
        }
        function search(item,match){
            if(!item || !item.visible)return null;
            if(match(item))return item;
            for(const child of item.children){
                const found=search(child,match);
                if(found)return found;
            }
            return null;
        }
        function press(label){
            const button=search(pickerLoader.item,item=>item.click && (item.tip ?? item.text ?? "").startsWith(label));
            if(!button)throw new Error("Missing "+label);
            mouseClick(button);
        }
        function draw() {
            const p=pickerLoader.item;
            press("Стрелка");
            mouseDrag(p,185,175,145,60);
            press("Рамка");
            mouseDrag(p,365,175,133,61);
            press("Текст");
            mouseClick(p,535,179);
            const input=search(p,item=>item.selectAll && item.accepted);
            input.text="s7";
            input.accepted();
            press("Размытие");
            mouseDrag(p,185,265,515,90);
        }
        function select(){
            const p=pickerLoader.item;
            mouseDrag(p,165,155,564,228);
            compare(p.selection.width,564);
            compare(p.selection.height,228);
        }
    }
    IpcHandler {
        target:"regionTest"
        function select():void {dragTest.select();}
        function frozenPath():string {return pickerLoader.item?.framePath ?? "";}
        function marks():string {return dragTest.marks();}
        function draw():void {dragTest.draw();}
        function undo():void {dragTest.press("Отменить · Ctrl+Z");}
        function redo():void {dragTest.press("Правка"); dragTest.wait(60); dragTest.press("Повторить · Ctrl+Y");}
        function save():void {dragTest.press("Сохранить ·");}
        function cancel():void {dragTest.mouseClick(pickerLoader.item,80,80,Qt.RightButton);}
        function state():string {return tools.page==="screenshot" && !pickerLoader.item ? "waiting" : tools.page;}
        function saved():string {return recorder.savedPath;}
        function offer():string {return feedback.actionText;}
        function compress():void {feedback.activated();}
        function message():string {return feedback.message;}
        function active():bool {return recorder.recording;}
        function accept():void {pickerLoader.item.confirm();}
    }
