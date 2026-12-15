# Keep the browser revision and OS dependencies aligned with Microsoft.Playwright,
# but service .NET independently of the browser image publication cadence.
FROM mcr.microsoft.com/dotnet/sdk:10.0-noble AS sdk
FROM mcr.microsoft.com/dotnet/aspnet:10.0-noble AS serviced-runtime

FROM sdk AS build
WORKDIR /src
COPY . .
RUN dotnet restore DorksAndDice.OperatorRuntime.slnx
RUN dotnet publish src/DorksAndDice.OperatorRuntime/DorksAndDice.OperatorRuntime.csproj \
    --configuration Release \
    --no-restore \
    --output /out

FROM mcr.microsoft.com/playwright/dotnet:v1.62.0-noble AS browser-base
USER root
# Require the expected upstream layout before replacing the old installation.
RUN test "$(readlink -f "$(command -v dotnet)")" = /usr/share/dotnet/dotnet \
    && rm -rf /usr/share/dotnet

FROM browser-base AS browser-test
COPY --from=sdk /usr/share/dotnet/ /usr/share/dotnet/
WORKDIR /src
COPY --chown=pwuser:pwuser . .
RUN chown pwuser:pwuser /src
USER pwuser

FROM browser-base AS runtime
COPY --from=serviced-runtime /usr/share/dotnet/ /usr/share/dotnet/
WORKDIR /app
COPY --from=build --chown=pwuser:pwuser /out/ ./
USER pwuser
ENV ASPNETCORE_URLS=http://0.0.0.0:8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "DorksAndDice.OperatorRuntime.dll"]
