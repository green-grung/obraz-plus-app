"""Foreground segmentation using a small CPU model."""
from io import BytesIO
import logging
import os
from threading import Lock

LOGGER = logging.getLogger(__name__)
_SESSION = None
_SEGMENTATION = Lock()


class CutoutError(Exception):
    pass


class AnalysisPhotoError(ValueError):
    pass


def prepare_analysis_photo(data):
    from PIL import Image, ImageOps
    from pillow_heif import register_heif_opener

    register_heif_opener(decode_threads=1)
    try:
        with Image.open(BytesIO(data), formats=("JPEG", "PNG", "WEBP", "HEIF")) as original:
            if original.width * original.height > 25_000_000:
                raise AnalysisPhotoError("Уменьши разрешение фото и попробуй ещё раз.")
            original.thumbnail((1600, 1600))
            image = ImageOps.exif_transpose(original).convert("RGB")
            output = BytesIO()
            image.save(output, format="JPEG", quality=88)
            return output.getvalue(), "image/jpeg"
    except AnalysisPhotoError:
        raise
    except (OSError, ValueError, Image.DecompressionBombError) as error:
        raise AnalysisPhotoError("Не удалось открыть фото. Выбери JPEG, PNG, WebP или HEIC.") from error


def remove_background(data):
    from PIL import Image, ImageOps

    global _SESSION
    try:
        os.environ.setdefault("OMP_NUM_THREADS", "2")
        from rembg import new_session, remove

        with Image.open(BytesIO(data)) as original:
            image = ImageOps.exif_transpose(original)
            if image.mode in ("RGBA", "LA") and image.getchannel("A").getextrema()[0] < 255:
                result = image.convert("RGBA")
            else:
                image.thumbnail((1200, 1200))
                with _SEGMENTATION:
                    if _SESSION is None:
                        _SESSION = new_session("u2netp", providers=["CPUExecutionProvider"])
                    result = remove(image.convert("RGB"), session=_SESSION)

        transparent, opaque = result.getchannel("A").getextrema()
        if transparent > 32 or opaque < 190:
            raise CutoutError("Не удалось отделить предмет от фона. Можно продолжить с исходным фото.")
        output = BytesIO()
        result.save(output, format="PNG")
        return output.getvalue()
    except CutoutError:
        raise
    except Exception as error:
        LOGGER.warning("Background removal failed (%s)", type(error).__name__)
        raise CutoutError("Не удалось удалить фон. Можно продолжить с исходным фото.") from error


def wardrobe_preview(data):
    from PIL import Image, ImageOps

    with Image.open(BytesIO(data)) as original:
        image = ImageOps.exif_transpose(original)
        image.thumbnail((360, 360))
        output = BytesIO()
        image.save(output, format="WEBP", quality=83)
        return output.getvalue()
