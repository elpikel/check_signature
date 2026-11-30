defmodule CheckSignatureWeb.PageController do
  use CheckSignatureWeb, :controller

  # The landing page is a self-contained static document (its own CSS/JS/fonts),
  # so we serve it verbatim rather than through the app's layout/asset pipeline.
  # It is embedded at compile time; @external_resource triggers recompilation
  # whenever the HTML changes.
  @landing_path Path.join(__DIR__, "page_html/landing.html")
  @external_resource @landing_path
  @landing File.read!(@landing_path)

  @blog_path Path.join(__DIR__, "page_html/blog.html")
  @external_resource @blog_path
  @blog File.read!(@blog_path)

  # Blog articles follow the same approach: one self-contained HTML document
  # per article, embedded at compile time and keyed by its URL slug.
  @article_paths Path.wildcard(Path.join(__DIR__, "page_html/blog/*.html"))
  for path <- @article_paths, do: @external_resource(path)
  @articles Map.new(@article_paths, &{Path.basename(&1, ".html"), File.read!(&1)})

  def home(conn, _params) do
    html(conn, @landing)
  end

  def blog(conn, _params) do
    html(conn, @blog)
  end

  def article(conn, %{"slug" => slug}) do
    case @articles do
      %{^slug => article} ->
        html(conn, article)

      _ ->
        conn |> put_status(:not_found) |> put_view(CheckSignatureWeb.ErrorHTML) |> render(:"404")
    end
  end
end
