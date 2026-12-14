package com.stellartechstudio.stellarone.ui.home

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AdBanner
import com.stellartechstudio.stellarone.ui.theme.Dimens
import kotlinx.coroutines.delay

/** Auto-advancing ad slots at the top of Home. */
@Composable
fun AdCarousel(ads: List<AdBanner>, onClick: (AdBanner) -> Unit) {
    val pager = rememberPagerState { ads.size }
    LaunchedEffect(pager, ads.size) {
        while (ads.size > 1) {
            delay(4500)
            if (!pager.isScrollInProgress) {
                pager.animateScrollToPage((pager.currentPage + 1) % ads.size)
            }
        }
    }
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        HorizontalPager(
            state = pager,
            pageSpacing = 12.dp,
            contentPadding = PaddingValues(0.dp),
            modifier = Modifier.fillMaxWidth().height(176.dp),
        ) { page ->
            AdBannerCard(ads[page]) { onClick(ads[page]) }
        }
        PageIndicator(ads.size, pager.currentPage)
    }
}

@Composable
private fun AdBannerCard(ad: AdBanner, onClick: () -> Unit) {
    val shape = RoundedCornerShape(Dimens.cardRadius)
    Box(
        Modifier
            .fillMaxSize()
            .clip(shape)
            .background(Brush.linearGradient(ad.colors.map { Color(it) }))
            .clickable(onClick = onClick),
    ) {
        Icon(
            ad.icon,
            null,
            tint = Color.White.copy(alpha = 0.14f),
            modifier = Modifier.align(Alignment.CenterEnd).size(130.dp).offset(x = 8.dp, y = 18.dp),
        )
        Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(
                stringResource(ad.badge),
                style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                color = Color(0xFF1A1300),
                modifier = Modifier.clip(CircleShape).background(Color(0xFFF2C14E)).padding(horizontal = 10.dp, vertical = 4.dp),
            )
            Text(
                stringResource(ad.title),
                style = MaterialTheme.typography.headlineSmall,
                color = Color.White,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.fillMaxWidth(0.8f),
            )
            Row(
                Modifier.clip(CircleShape).background(Color.White).height(36.dp).padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(stringResource(R.string.ad_cta), style = MaterialTheme.typography.labelLarge, color = Color.Black)
                Spacer(Modifier.width(6.dp))
                Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(16.dp), tint = Color.Black)
            }
        }
    }
}

/** Capsule for the current page, dots for the rest. */
@Composable
private fun PageIndicator(count: Int, current: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        repeat(count) { i ->
            val width by animateDpAsState(if (i == current) 18.dp else 6.dp, label = "dot")
            Box(
                Modifier
                    .size(width = width, height = 6.dp)
                    .clip(CircleShape)
                    .background(
                        if (i == current) MaterialTheme.colorScheme.primary
                        else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.3f),
                    ),
            )
        }
    }
}
