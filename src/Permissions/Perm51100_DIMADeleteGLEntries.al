permissionset 51100 "DELETE G/L ENTRY"
{
    Assignable = true;

    Caption = 'DIMA - Eliminar movimientos contables';

    Permissions =
        tabledata "G/L Entry" = RIMD,
        tabledata "G/L Register" = RMD;
}