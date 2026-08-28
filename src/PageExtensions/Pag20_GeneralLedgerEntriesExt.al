pageextension 51100 "DIMA General Ledger Entries" extends "General Ledger Entries"
{
    actions
    {
        addlast("F&unctions")
        {
            action(DIMADeleteGLEntries)
            {
                ApplicationArea = All;
                Caption = 'Eliminar movs.';
                ToolTip = 'Elimina permanentemente los movimientos contables seleccionados. Esta acción no se puede deshacer.';
                Image = Delete;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    GLEntry: Record "G/L Entry";
                    DeleteGLEntries: Codeunit "DIMA Delete G/L Entries";
                begin
                    /*
                    ========================================================
                    OBTENER ÚNICAMENTE LAS LÍNEAS SELECCIONADAS
                    ========================================================
                    */

                    CurrPage.SetSelectionFilter(GLEntry);

                    /*
                    ========================================================
                    ENVIAR LA SELECCIÓN AL CODEUNIT
                    ========================================================
                    */

                    DeleteGLEntries.DeleteSelectedGLEntries(GLEntry);

                    /*
                    ========================================================
                    ACTUALIZAR LA PÁGINA
                    ========================================================
                    */

                    CurrPage.Update(false);
                end;
            }
        }
    }
}