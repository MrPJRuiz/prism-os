DefinitionBlock ("", "SSDT", 2, "PRISM", "TESTI2C", 1)
{
    Scope (\_SB)
    {
        Device (TSTB) { Name (_HID, "PRSM0001") }
        Device (REFS)
        {
            Name (_HID, "MSFT8000")
            Name (_UID, One)
            Name (_CRS, ResourceTemplate () {
                I2cSerialBusV2 (0xFFFF, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.TSTB", 0, ResourceConsumer, , Exclusive, )
            })
        }
        Device (LIVE)
        {
            Name (_HID, "MSFT8000")
            Name (_UID, 0x02)
            Name (_CRS, ResourceTemplate () {
                I2cSerialBusV2 (0x50, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.TSTB", 0, ResourceConsumer, , Exclusive, )
            })
        }
        Device (REAL)
        {
            Name (_HID, "PRSM0002")
            Name (_CRS, ResourceTemplate () {
                I2cSerialBusV2 (0x51, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.TSTB", 0, ResourceConsumer, , Exclusive, )
            })
        }
    }
}
