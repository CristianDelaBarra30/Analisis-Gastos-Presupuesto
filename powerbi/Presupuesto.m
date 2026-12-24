// Consulta "Presupuesto". Cambia la ruta del CSV por la de tu equipo.
let
    Origen = Csv.Document(File.Contents("C:\RUTA\Presupuesto.csv"), [Delimiter=";", Columns=5, Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Encabezados = Table.PromoteHeaders(Origen, [PromoteAllScalars=true]),
    Tipos = Table.TransformColumnTypes(Encabezados, {{"CATEGORIA", type text}, {"centro_costo", type text}, {"fecha", type date}, {" monto_presupuestado ", Currency.Type}, {"version_presupuesto", type text}}, "es-CL"),
    // Una sola versión: Budget, Forecast Q1 y Forecast Q2 no se suman entre sí
    SoloBudget = Table.SelectRows(Tipos, each Text.Trim([version_presupuesto]) = "Budget"),
    TextoLimpio = Table.TransformColumns(SoloBudget, {{"CATEGORIA", each Text.Trim(Text.Lower(_)), type text}, {"centro_costo", each Text.Replace(Text.Trim(Text.Lower(_)), "-", ""), type text}}),
    SinFantasmas = Table.SelectRows(TextoLimpio, each not List.Contains({"ti999", "mk0123", "tec1213"}, [centro_costo])),
    CategoriaLimpia = Table.TransformColumns(SinFantasmas, {{"CATEGORIA", each if Text.Contains(_, "admin") then "administracion" else if Text.Contains(_, "activo") or _ = "af" then "activo fijo" else _, type text}}),
    Mes = Table.AddColumn(CategoriaLimpia, "Mes", each Date.StartOfMonth([fecha]), type date),
    Agrupado = Table.Group(Mes, {"CATEGORIA", "centro_costo", "Mes"}, {{"presupuesto_total", each List.Sum([#" monto_presupuestado "]), Currency.Type}}),
    Clave = Table.AddColumn(Agrupado, "Clave", each [CATEGORIA] & "-" & [centro_costo] & "-" & Date.ToText([Mes], "yyyy-MM"), type text)
in
    Clave
