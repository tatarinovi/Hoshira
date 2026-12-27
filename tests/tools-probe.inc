        function populate():void {
            const e=editorLoader.item;
            e.add("clock");
            e.change(e.selected,{x:500,y:160});
            e.add("weather");
            e.add("music");
        }
        function revert():void {editorLoader.item.undo();}
        function repeatEdit():void {editorLoader.item.redo();}
        function commit():void {editorLoader.item.save();}
        function abandon():void {editorLoader.item.dismiss();}
        function menuKind():string {return tools.widgetMenu?"widget":tools.page;}
        function editCard():void {cardLoader.item.children[0].click();}
        function removeCard():void {cardLoader.item.children[1].click();}
        function selectedCard():int {return editorLoader.item.selected;}
        function openGallery():void {cardLoader.item.children[1].click();}
        function canChoose():bool {return !!stripProbe.item?.canChoose();}
        function pick():void {stripProbe.item.pick();}
