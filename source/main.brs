sub Main(args as dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)

    ' The scene asks to exit by setting m.global.exitApp (see MainScene.brs).
    globalNode = screen.getGlobalNode()
    globalNode.addField("exitApp", "boolean", true)
    globalNode.observeField("exitApp", port)

    screen.CreateScene("MainScene")
    screen.Show()

    while true
        msg = wait(0, port)
        msgType = type(msg)
        if msgType = "roSGScreenEvent" and msg.IsScreenClosed() then return
        if msgType = "roSGNodeEvent" and msg.getField() = "exitApp" and msg.getData() = true then
            screen.Close()
            return
        end if
    end while
end sub
