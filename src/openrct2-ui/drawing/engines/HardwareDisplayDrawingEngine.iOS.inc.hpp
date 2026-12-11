/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/
// Included inside HardwareDisplayDrawingEngine's private section on iOS. Keeps
// the Metal presentation and rotation recovery out of the upstream file.

    void IosBeforeCreateRenderer()
    {
        SDL_SetHint(SDL_HINT_RENDER_DRIVER, "metal");
    }

    void IosAfterCreateRenderer()
    {
        Guard::Assert(_sdlRenderer != nullptr, "Failed to create accelerated SDL renderer: %s", SDL_GetError());
        SDL_RendererInfo rendererInfo = {};
        Guard::Assert(
            SDL_GetRendererInfo(_sdlRenderer, &rendererInfo) == 0, "Failed to inspect SDL renderer: %s", SDL_GetError());
        Guard::Assert(
            rendererInfo.name != nullptr && std::strcmp(rendererInfo.name, "metal") == 0,
            "OpenRCT2 Touch requires SDL's Metal renderer, got: %s",
            rendererInfo.name == nullptr ? "unknown" : rendererInfo.name);
        LOG_INFO("[OpenRCT2Touch] renderer: driver=%s flags=0x%x", rendererInfo.name, rendererInfo.flags);
        os_log_info(
            OS_LOG_DEFAULT, "[OpenRCT2Touch] renderer: driver=%{public}s flags=0x%x", rendererInfo.name, rendererInfo.flags);
    }

    void IosAfterResize(uint32_t width, uint32_t height, uint32_t format)
    {
        SDL_RenderSetViewport(_sdlRenderer, nullptr);
        SDL_RenderSetClipRect(_sdlRenderer, nullptr);
        int32_t windowWidth = 0;
        int32_t windowHeight = 0;
        int32_t drawableWidth = 0;
        int32_t drawableHeight = 0;
        SDL_GetWindowSize(_window, &windowWidth, &windowHeight);
        SDL_GetRendererOutputSize(_sdlRenderer, &drawableWidth, &drawableHeight);
        LOG_INFO(
            "[OpenRCT2Touch] presentation: window_points=%dx%d drawable_pixels=%dx%d canvas=%ux%u ui_scale=%.2f "
            "safe_area_points=top:%.0f,left:%.0f,bottom:%.0f,right:%.0f texture=%s",
            windowWidth, windowHeight, drawableWidth, drawableHeight, width, height, Config::Get().general.windowScale,
            GetIosSafeArea().top, GetIosSafeArea().left, GetIosSafeArea().bottom, GetIosSafeArea().right,
            SDL_GetPixelFormatName(format));
        os_log_info(
            OS_LOG_DEFAULT,
            "[OpenRCT2Touch] presentation: window_points=%dx%d drawable_pixels=%dx%d canvas=%ux%u ui_scale=%.2f "
            "safe_area_points=top:%.0f,left:%.0f,bottom:%.0f,right:%.0f texture=%{public}s",
            windowWidth, windowHeight, drawableWidth, drawableHeight, width, height, Config::Get().general.windowScale,
            GetIosSafeArea().top, GetIosSafeArea().left, GetIosSafeArea().bottom, GetIosSafeArea().right,
            SDL_GetPixelFormatName(format));
    }

    void IosBeforeDraw()
    {
        RestoreIosCanvasFrame();
        int32_t windowWidth = 0;
        int32_t windowHeight = 0;
        const IosSafeArea canvas = GetIosSafeArea();
        if (canvas.windowWidth > 0 && canvas.windowHeight > 0)
        {
            windowWidth = canvas.windowWidth;
            windowHeight = canvas.windowHeight;
        }
        else
        {
            SDL_GetWindowSize(_window, &windowWidth, &windowHeight);
        }
        if (windowWidth > 0 && windowHeight > 0
            && (windowWidth != static_cast<int32_t>(_width) || windowHeight != static_cast<int32_t>(_height)
                || windowWidth != _uiContext.GetWidth() || windowHeight != _uiContext.GetHeight()))
        {
            // Recover before drawing so this frame is not a stretched portrait
            // canvas in a landscape drawable (or the reverse).
            _uiContext.TriggerResize();
        }
    }

    void PresentTexture(SDL_Texture* texture)
    {
        // iOS Metal keeps the previous drawable viewport across rotation.
        // Without a reset, a portrait clip is applied to a landscape drawable
        // and the right side of the frame stays uncleared (grey void / seam).
        SDL_RenderSetViewport(_sdlRenderer, nullptr);
        SDL_RenderSetClipRect(_sdlRenderer, nullptr);
        RestoreIosCanvasFrame();
        SDL_SetRenderDrawColor(_sdlRenderer, 0, 0, 0, 255);
        SDL_RenderClear(_sdlRenderer);
        int32_t drawableWidth = 0;
        int32_t drawableHeight = 0;
        const IosSafeArea canvas = GetIosSafeArea();
        if (canvas.windowWidth > 0 && canvas.windowHeight > 0 && canvas.scale > 0)
        {
            drawableWidth = static_cast<int32_t>(std::lround(static_cast<double>(canvas.windowWidth) * canvas.scale));
            drawableHeight = static_cast<int32_t>(std::lround(static_cast<double>(canvas.windowHeight) * canvas.scale));
        }
        else
        {
            SDL_GetRendererOutputSize(_sdlRenderer, &drawableWidth, &drawableHeight);
        }
        SDL_Rect dest{ 0, 0, drawableWidth, drawableHeight };
        SDL_RenderCopy(_sdlRenderer, texture, nullptr, &dest);
    }
