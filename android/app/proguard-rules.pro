# Preserve Readium / ViewPager methods invoked reflectively by MainActivity for 3D page turns.
-keepclassmembers class org.readium.r2.navigator.** {
    public boolean goForward(boolean);
    public boolean goBackward(boolean);
}
-keepclassmembers class * extends androidx.fragment.app.Fragment {
    public boolean goForward(boolean);
    public boolean goBackward(boolean);
}
-keepclassmembers class androidx.viewpager.widget.ViewPager {
    public int getCurrentItem();
    public androidx.viewpager.widget.PagerAdapter getAdapter();
}
-keepclassmembers class androidx.viewpager.widget.PagerAdapter {
    public int getCount();
}
-keepclassmembers class androidx.viewpager2.widget.ViewPager2 {
    public int getCurrentItem();
    public androidx.recyclerview.widget.RecyclerView$Adapter getAdapter();
}
-keepclassmembers class androidx.recyclerview.widget.RecyclerView$Adapter {
    public int getItemCount();
}
