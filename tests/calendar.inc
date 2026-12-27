    Component.onCompleted: {
        month = new Date(2024, 11, 1)
        changeMonth(1)
        const january = month.getFullYear() === 2025 && month.getMonth() === 0
        changeMonth(-1)
        if (january && month.getFullYear() === 2024 && month.getMonth() === 11)
            console.log("CALENDAR_OK")
        month = new Date(now.getFullYear(), now.getMonth(), 1)
        selectedDate = now
    }
