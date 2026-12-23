// Consulta "Gastos". Cambia la ruta del CSV por la de tu equipo.
let
    Origen = Csv.Document(File.Contents("C:\RUTA\Gastos.csv"), [Delimiter=";", Columns=7, Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Encabezados = Table.PromoteHeaders(Origen, [PromoteAllScalars=true]),
    SinColumnaVacia = Table.RemoveColumns(Encabezados, {""}),
    Tipos = Table.TransformColumnTypes(SinColumnaVacia, {{"id_gasto", Int64.Type}, {"fecha", type date}, {"centro_costo", type text}, {"categoria", type text}, {"subcategoria", type text}, {" monto ", Currency.Type}}, "es-CL"),
    TextoLimpio = Table.TransformColumns(Tipos, {{"categoria", each Text.Trim(Text.Lower(_)), type text}, {"centro_costo", each Text.Replace(Text.Trim(Text.Lower(_)), "-", ""), type text}}),
    // La categoría se normaliza ANTES de armar la clave, igual que en Presupuesto
    CategoriaLimpia = Table.AddColumn(TextoLimpio, "categoria_limpia", each if Text.Contains([categoria], "admin") then "administracion" else if Text.Contains([categoria], "activo") or [categoria] = "af" then "activo fijo" else [categoria], type text),
    Mes = Table.AddColumn(CategoriaLimpia, "Mes", each Date.StartOfMonth([fecha]), type date),
    Clave = Table.AddColumn(Mes, "clave", each [categoria_limpia] & "-" & [centro_costo] & "-" & Date.ToText([Mes], "yyyy-MM"), type text)
in
    Clave
