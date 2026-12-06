#!/usr/bin/env python3
import inspect
import ytmusicapi.mixins.browsing as b
src = inspect.getsource(b)
i = src.find('def get_song')
print(src[i+9000:i+12000])
