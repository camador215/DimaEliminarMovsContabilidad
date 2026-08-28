codeunit 51100 "DIMA Delete G/L Entries"
{
    Permissions =
        tabledata "G/L Entry" = rd,
        tabledata "G/L Register" = rmd;

    procedure DeleteSelectedGLEntries(var GLEntry: Record "G/L Entry")
    var
        SelectedEntries: Record "G/L Entry" temporary;
        GLRegister: Record "G/L Register";
        RegisterToDelete: Record "G/L Register" temporary;
        RegisterToModify: Record "G/L Register" temporary;
        SelectedCount: Integer;
        DeleteRegisterCount: Integer;
        ModifyRegisterCount: Integer;
        ConfirmText: Text;
    begin
        /*
        ================================================================
        1. COPIAR EXPLÍCITAMENTE LOS ENTRY NO. SELECCIONADOS
        ================================================================

        IMPORTANTÍSIMO:

        No utilizamos MarkedOnly() después.

        Guardamos físicamente los Entry No. seleccionados
        en un Record temporal.

        De esta forma sabemos exactamente qué registros
        fueron seleccionados en la página.
        ================================================================
        */

        if GLEntry.FindSet() then
            repeat
                SelectedEntries.Init();

                SelectedEntries."Entry No." :=
                    GLEntry."Entry No.";

                SelectedEntries.Insert();

                SelectedCount += 1;

            until GLEntry.Next() = 0;


        /*
        ================================================================
        2. VALIDAR SELECCIÓN
        ================================================================
        */

        if SelectedCount = 0 then
            Error(
                'Debe seleccionar al menos una línea contable.');


        /*
        ================================================================
        3. ANALIZAR LOS G/L REGISTER AFECTADOS
        ================================================================
        */

        SelectedEntries.Reset();

        if SelectedEntries.FindSet() then
            repeat

                GLRegister.Reset();

                GLRegister.SetFilter(
                    "From Entry No.",
                    '<=%1',
                    SelectedEntries."Entry No.");

                GLRegister.SetFilter(
                    "To Entry No.",
                    '>=%1',
                    SelectedEntries."Entry No.");

                if GLRegister.FindFirst() then
                    AnalyzeRegister(
                        GLRegister,
                        SelectedEntries,
                        RegisterToDelete,
                        RegisterToModify);

            until SelectedEntries.Next() = 0;


        /*
        ================================================================
        4. CONTAR RESULTADOS
        ================================================================
        */

        DeleteRegisterCount :=
            RegisterToDelete.Count();

        ModifyRegisterCount :=
            RegisterToModify.Count();


        /*
        ================================================================
        5. CONFIRMACIÓN
        ================================================================
        */

        ConfirmText :=
            StrSubstNo(
                'Está a punto de eliminar físicamente %1 movimiento(s) contable(s).%2%2' +
                //'G/L Register que serán eliminados: %3.%2' +
                //'G/L Register que serán ajustados: %4.%2%2' +
                'Esta operación NO se puede deshacer.%2%2' +
                '¿Desea continuar?',
                SelectedCount,
                '\',
                DeleteRegisterCount,
                ModifyRegisterCount);

        if not Confirm(ConfirmText, false) then
            exit;


        /*
        ================================================================
        6. ELIMINAR ÚNICAMENTE LOS ENTRY NO. SELECCIONADOS
        ================================================================
        */

        SelectedEntries.Reset();

        if SelectedEntries.FindSet() then
            repeat

                GLEntry.Reset();

                GLEntry.SetRange(
                    "Entry No.",
                    SelectedEntries."Entry No.");

                if GLEntry.FindFirst() then
                    GLEntry.Delete(true);

            until SelectedEntries.Next() = 0;


        /*
        ================================================================
        7. ELIMINAR LOS G/L REGISTER QUE QUEDARON VACÍOS
        ================================================================
        */

        RegisterToDelete.Reset();

        if RegisterToDelete.FindSet() then
            repeat

                GLRegister.Reset();

                if GLRegister.Get(
                    RegisterToDelete."No.")
                then
                    GLRegister.Delete(true);

            until RegisterToDelete.Next() = 0;


        /*
        ================================================================
        8. AJUSTAR LOS G/L REGISTER SOBREVIVIENTES
        ================================================================
        */

        RegisterToModify.Reset();

        if RegisterToModify.FindSet() then
            repeat

                GLRegister.Reset();

                if GLRegister.Get(
                    RegisterToModify."No.")
                then begin

                    GLRegister."From Entry No." :=
                        RegisterToModify."From Entry No.";

                    GLRegister."To Entry No." :=
                        RegisterToModify."To Entry No.";

                    GLRegister.Modify(true);
                end;

            until RegisterToModify.Next() = 0;


        /*
        ================================================================
        9. MENSAJE FINAL
        ================================================================
        */

        Message(
            '%1 movimiento(s) contable(s) fueron eliminados físicamente.%2',
            // '%3 G/L Register fueron eliminados.%2' +
            // '%4 G/L Register fueron ajustados.',
            SelectedCount,
            '\',
            DeleteRegisterCount,
            ModifyRegisterCount);
    end;


    local procedure AnalyzeRegister(
        GLRegister: Record "G/L Register";
        var SelectedEntries: Record "G/L Entry" temporary;
        var RegisterToDelete: Record "G/L Register" temporary;
        var RegisterToModify: Record "G/L Register" temporary)
    var
        GLEntry: Record "G/L Entry";
        FirstEntryNo: Integer;
        LastEntryNo: Integer;
        FirstRemainingEntryNo: Integer;
        LastRemainingEntryNo: Integer;
        SelectedInRegister: Integer;
        TotalInRegister: Integer;
    begin
        /*
        ================================================================
        EVITAR PROCESAR EL MISMO REGISTER DOS VECES
        ================================================================
        */

        if RegisterToDelete.Get(
            GLRegister."No.")
        then
            exit;

        if RegisterToModify.Get(
            GLRegister."No.")
        then
            exit;


        /*
        ================================================================
        RANGO ORIGINAL
        ================================================================
        */

        FirstEntryNo :=
            GLRegister."From Entry No.";

        LastEntryNo :=
            GLRegister."To Entry No.";


        /*
        ================================================================
        CONTAR TODAS LAS G/L ENTRY DEL REGISTER
        ================================================================
        */

        GLEntry.Reset();

        GLEntry.SetRange(
            "Entry No.",
            FirstEntryNo,
            LastEntryNo);

        TotalInRegister :=
            GLEntry.Count();


        /*
        ================================================================
        CONTAR CUÁNTAS ENTRADAS SELECCIONADAS PERTENECEN AL REGISTER
        ================================================================
        */

        SelectedInRegister := 0;

        SelectedEntries.Reset();

        if SelectedEntries.FindSet() then
            repeat

                if (SelectedEntries."Entry No." >= FirstEntryNo) and
                   (SelectedEntries."Entry No." <= LastEntryNo)
                then
                    SelectedInRegister += 1;

            until SelectedEntries.Next() = 0;


        /*
        ================================================================
        CASO 1
        TODAS LAS ENTRADAS DEL REGISTER SERÁN ELIMINADAS
        ================================================================
        */

        if SelectedInRegister = TotalInRegister then begin

            RegisterToDelete.Init();

            RegisterToDelete."No." :=
                GLRegister."No.";

            RegisterToDelete.Insert();

            exit;
        end;


        /*
        ================================================================
        CASO 2
        EL REGISTER SOBREVIVE

        BUSCAMOS LA PRIMERA ENTRY QUE NO SERÁ ELIMINADA
        ================================================================
        */

        GLEntry.Reset();

        GLEntry.SetRange(
            "Entry No.",
            FirstEntryNo,
            LastEntryNo);

        if GLEntry.FindFirst() then
            repeat

                if not IsEntrySelected(
                    GLEntry."Entry No.",
                    SelectedEntries)
                then begin

                    FirstRemainingEntryNo :=
                        GLEntry."Entry No.";

                    break;
                end;

            until GLEntry.Next() = 0;


        /*
        ================================================================
        BUSCAMOS LA ÚLTIMA ENTRY QUE NO SERÁ ELIMINADA
        ================================================================
        */

        GLEntry.Reset();

        GLEntry.SetRange(
            "Entry No.",
            FirstEntryNo,
            LastEntryNo);

        if GLEntry.FindLast() then
            repeat

                if not IsEntrySelected(
                    GLEntry."Entry No.",
                    SelectedEntries)
                then begin

                    LastRemainingEntryNo :=
                        GLEntry."Entry No.";

                    break;
                end;

            until GLEntry.Next(-1) = 0;


        /*
        ================================================================
        GUARDAR LOS NUEVOS EXTREMOS DEL REGISTER
        ================================================================

        EJEMPLO:

        ORIGINAL:

        100
        101
        102 ← eliminar
        103
        104

        RESULTADO:

        100
        101
        103
        104

        From = 100
        To   = 104

        ---------------------------------------------------------------

        OTRO EJEMPLO:

        100 ← eliminar
        101
        102
        103
        104 ← eliminar

        RESULTADO:

        101
        102
        103

        From = 101
        To   = 103

        ---------------------------------------------------------------

        OTRO:

        100
        101
        102 ← eliminar
        103 ← eliminar
        104

        RESULTADO:

        100
        101
        104

        From = 100
        To   = 104

        ================================================================
        */

        RegisterToModify.Init();

        RegisterToModify."No." :=
            GLRegister."No.";

        RegisterToModify."From Entry No." :=
            FirstRemainingEntryNo;

        RegisterToModify."To Entry No." :=
            LastRemainingEntryNo;

        RegisterToModify.Insert();
    end;


    local procedure IsEntrySelected(
        EntryNo: Integer;
        var SelectedEntries: Record "G/L Entry" temporary): Boolean
    begin
        /*
        ================================================================
        COMPROBAR SI EL ENTRY NO. ESTÁ EN LA SELECCIÓN TEMPORAL
        ================================================================
        */

        SelectedEntries.Reset();

        SelectedEntries.SetRange(
            "Entry No.",
            EntryNo);

        exit(
            not SelectedEntries.IsEmpty());
    end;
}